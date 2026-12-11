#if Syntax
    public import SwiftSyntax
    import SwiftSyntaxBuilder
    public import Algebra_Shape_Macro_Support

    extension Operation {
        // UNFROZEN: a record of a protocol analysis that gains fields as the macro learns more.
        public struct Analysis {
            // UNFROZEN: a record of one requirement that gains fields as the macro learns more.
            public struct Symbol {
                // UNFROZEN: a record of one input that gains fields as the macro learns more.
                public struct Input {
                    public let parameter: Signature.Parameter
                    public let type: TypeSyntax
                }

                public let signature: Signature
                public let name: String
                public let variant: String?
                public let isPrimary: Bool
                public let inputs: [Input]
                public let output: TypeSyntax
                public let failure: TypeSyntax

                public let refusals: [String]
            }

            public let declaration: ProtocolDeclSyntax
            public let owner: TypeSyntax
            public let symbols: [Symbol]
            public let diagnostics: [String]

            public init(
                declaration: ProtocolDeclSyntax,
                owner: TypeSyntax,
                shadowed: Set<String> = []
            ) {
                self.declaration = declaration
                self.owner = owner
                let functions = declaration.memberBlock.members.compactMap { $0.decl.as(FunctionDeclSyntax.self) }
                let signatures = functions.map(Signature.init)
                let counts = Dictionary(grouping: signatures, by: \.name.text).mapValues(\.count)
                let names = signatures.map { signature -> (name: String, variant: String?, isPrimary: Bool) in
                    let base = signature.name.text
                    let isPrimary = base == "callAsFunction"
                    var variant: String?
                    if counts[base, default: 0] > 1, let first = signature.parameters.first {
                        let label = first.label.text
                        variant = "\(label.prefix(1).uppercased())\(label.dropFirst())"
                    }
                    let stem = isPrimary ? "Run" : "\(base.prefix(1).uppercased())\(base.dropFirst())"
                    let name = isPrimary ? (variant ?? stem) : "\(stem)\(variant ?? "")"
                    return (name, variant, isPrimary)
                }
                let qualify = DomainQualifier(owner: owner, names: shadowed.union(Self.derived).union(names.map(\.name)))
                var reasons: [String] = []
                symbols = zip(signatures, names).map { signature, naming in
                    if signature.declaration.genericParameterClause != nil {
                        reasons.append("`\(signature.selector)` is generic; \(Self.monomorphic)")
                    }
                    for parameter in signature.parameters where Self.isOpaque(parameter.type) {
                        reasons.append(
                            "`\(signature.selector)` takes a `\(parameter.type.trimmedDescription)`, which makes it generic; \(Self.monomorphic)"
                        )
                    }
                    return Symbol(
                        signature: signature,
                        name: naming.name,
                        variant: naming.variant,
                        isPrimary: naming.isPrimary,
                        inputs: signature.parameters.map { Symbol.Input(parameter: $0, type: qualify.rewrite($0.type)) },
                        output: qualify.rewrite(signature.output),
                        failure: signature.failure.map(qualify.rewrite)
                            ?? TypeSyntax(stringLiteral: signature.isUntypedThrows ? "any Swift.Error" : "Never"),
                        refusals: signature.parameters.compactMap { Self.refusal(of: $0, in: signature) }
                    )
                }
                diagnostics = reasons
            }
        }
    }

    extension Operation.Analysis.Symbol {
        public var `case`: String { "\(name.prefix(1).lowercased())\(name.dropFirst())" }

        @available(*, deprecated, renamed: "case")
        public var caseName: String { `case` }

        public var algebra: Algebra.Shape.Operation {
            Algebra.Shape.Operation(
                `case`,
                input: .product(inputs.map { Algebra.Shape.Syntax.Expression($0.type, parameters: []).algebra }),
                output: signature.isVoid ? .unit : Algebra.Shape.Syntax.Expression(output, parameters: []).algebra,
                effect: signature.effects.map { .init($0.trimmedDescription, scope: ["Swift", "Effects"]) }
            )
        }

        public var transfers: Bool { inputs.contains { $0.parameter.transfers } }

        public func input(owner: String) -> String { "\(owner).\(name).Input" }

        @available(*, deprecated, renamed: "input(owner:)")
        public func inputPath(owner: String) -> String { input(owner: owner) }

        public func parameter(owner: String) -> String {
            "\(transfers ? "consuming " : "")\(input(owner: owner))"
        }

        @available(*, deprecated, renamed: "parameter(owner:)")
        public func inputParameter(owner: String) -> String { parameter(owner: owner) }

        public var construction: String {
            inputs.map { input in
                let declaration = input.parameter.declaration
                let label = declaration.firstName.tokenKind == .wildcard ? "" : "\(declaration.firstName.text): "
                return "\(label)\(input.parameter.owned.trimmedDescription)"
            }.joined(separator: ", ")
        }

        public var effects: String {
            signature.effects.map { " \($0.trimmedDescription)" } ?? ""
        }

        public var prefix: String {
            (signature.effects?.throwsClause != nil ? "try " : "")
                + (signature.effects?.asyncSpecifier != nil ? "await " : "")
        }
    }

    extension Operation.Analysis {
        static let nonescapable: Set<String> = [
            "Span", "RawSpan", "MutableSpan", "MutableRawSpan", "OutputSpan", "OutputRawSpan", "UTF8Span",
        ]

        static func refusal(of parameter: Operation.Signature.Parameter, in signature: Operation.Signature) -> String? {
            if parameter.isInout {
                return "`\(signature.selector)` has an inout parameter; an operation's input is an owned value, not a state transition"
            }
            let type = parameter.type.as(AttributedTypeSyntax.self)?.baseType ?? parameter.type
            let qualified = type.as(MemberTypeSyntax.self).flatMap { member in
                member.baseType.as(IdentifierTypeSyntax.self)?.name.text == "Swift" ? member.name.text : nil
            }
            if let qualified, nonescapable.contains(qualified) {
                return "`\(signature.selector)` takes a `\(parameter.type.trimmedDescription)`, which is nonescapable; an operation's input is an owned value"
            }
            return nil
        }

        static let monomorphic =
            "an operation's input is one value. Declare the operation over one type and write the generic function in an extension that calls it"

        static func isOpaque(_ type: TypeSyntax) -> Bool {
            type.tokens(viewMode: .sourceAccurate).contains { $0.tokenKind == .keyword(.some) }
        }

        public static let derived = [
            "Input", "Output", "Failure", "Application", "Run",
        ]

        public var algebra: Algebra.Shape.Signature {
            get throws(Algebra.Shape.Failure) {
                do {
                    return try Algebra.Shape.Signature(symbols.map(\.algebra))
                } catch {
                    throw Algebra.Shape.Failure(String(describing: error))
                }
            }
        }
    }

    private final class DomainQualifier: SyntaxRewriter {
        let owner: TypeSyntax
        let names: Set<String>

        init(owner: TypeSyntax, names: Set<String>) {
            self.owner = owner
            self.names = names
        }

        func rewrite(_ type: TypeSyntax) -> TypeSyntax {
            TypeSyntax(visit(type))
        }

        override func visit(_ node: IdentifierTypeSyntax) -> TypeSyntax {
            guard
                node.moduleSelector == nil,
                node.genericArgumentClause == nil,
                names.contains(node.name.text)
            else { return super.visit(node) }
            return TypeSyntax(
                MemberTypeSyntax(baseType: owner.trimmed, name: .identifier(node.name.text))
            )
        }
    }
#endif
