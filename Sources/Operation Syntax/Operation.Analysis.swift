#if Syntax
    public import SwiftSyntax
    import SwiftParser
    import SwiftSyntaxBuilder
    public import Algebra_Shape_Syntax

    extension Operation {
        // UNFROZEN: a record of a protocol analysis that gains fields as the macro learns more.
        public struct Analysis {
            public let declaration: ProtocolDeclSyntax
            public let owner: TypeSyntax
            public let symbols: [Symbol]
            public let diagnostics: [String]

            public init(
                declaration: ProtocolDeclSyntax,
                owner: TypeSyntax,
                shadowed: Set<String> = [],
                derived: [String] = Operation.Analysis.derived
            ) {
                self.declaration = declaration
                self.owner = owner
                let functions = declaration.memberBlock.members.compactMap { $0.decl.as(FunctionDeclSyntax.self) }
                let conditional = declaration.memberBlock.members.compactMap { $0.decl.as(IfConfigDeclSyntax.self) }
                    .filter(Self.declaresFunction)
                let signatures = functions.map(Signature.init)
                let overloads = Dictionary(grouping: signatures, by: { Self.unescaped($0.name.text) })
                let names = signatures.map { signature -> (name: String, variant: String?, isPrimary: Bool) in
                    let base = Self.unescaped(signature.name.text)
                    let isPrimary = base == "callAsFunction"
                    let variant = Self.variant(of: signature, among: overloads[base] ?? [])
                    let stem = isPrimary ? "Run" : Self.stem(of: signature.name.text, varied: variant != nil)
                    let name = isPrimary ? (variant ?? stem) : "\(stem)\(variant ?? "")"
                    return (name, variant, isPrimary)
                }
                let qualify = DomainQualifier(owner: owner, names: shadowed.union(derived).union(names.map(\.name)))
                var reasons: [String] = conditional.map { _ in
                    "`\(declaration.name.text)` declares operations inside `#if`, which a macro cannot evaluate; declare them outside it"
                }
                let symbolNames = Set(names.map(\.name))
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
                        output: qualify.rewrite(Operation.Signature.optional(signature.output)),
                        failure: signature.failure.map(qualify.rewrite)
                            ?? TypeSyntax(stringLiteral: signature.isUntypedThrows ? "any Swift.Error" : "Never"),
                        refusals: signature.parameters.compactMap { Self.refusal(of: $0, in: signature) }
                            + Self.refusals(of: signature, named: naming.name, owner: owner, symbols: symbolNames)
                    )
                }
                diagnostics = reasons
            }
        }
    }

    extension Operation.Analysis {
        static func unescaped(_ name: String) -> String { name.filter { $0 != "`" } }

        static func stem(of name: String, varied: Bool) -> String {
            let bare = unescaped(name)
            return varied || bare.isValidSwiftIdentifier(for: .memberAccess) ? capitalized(bare) : name
        }

        static func capitalized(_ name: String) -> String { "\(name.prefix(1).uppercased())\(name.dropFirst())" }

        static func variant(of signature: Operation.Signature, among overloads: [Operation.Signature]) -> String? {
            let labels = signature.parameters.map(\.label.text)
            guard overloads.count > 1, !labels.isEmpty else { return nil }
            let told = labels.indices.first { last in
                overloads.count { $0.parameters.map(\.label.text).prefix(last + 1) == labels.prefix(last + 1) } == 1
            }
            return labels.prefix((told ?? labels.endIndex - 1) + 1).map { capitalized(unescaped($0)) }.joined()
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
            if parameter.convention == .unsupported {
                return "`\(signature.selector)` has a parameter specifier, such as `isolated`, that an operation's input cannot keep"
            }
            if parameter.name.tokenKind == .wildcard {
                return "`\(signature.selector)` has an unnamed parameter; an operation's input stores each parameter under its name"
            }
            let attributed = parameter.type.as(AttributedTypeSyntax.self)
            let type = attributed?.baseType ?? parameter.type
            if attributed?.attributes.contains(where: { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "autoclosure" }) == true {
                return "`\(signature.selector)` takes an `@autoclosure`; an operation's input stores a value, so take the closure itself"
            }
            if !parameter.isEscaping, Self.unwrapped(type).is(FunctionTypeSyntax.self) {
                return "`\(signature.selector)` takes a closure that is not `@escaping`; an operation's input stores it"
            }
            let qualified =
                type.as(MemberTypeSyntax.self).flatMap { member in
                    member.baseType.as(IdentifierTypeSyntax.self)?.name.text == "Swift" ? member.name.text : nil
                }
                ?? type.as(IdentifierTypeSyntax.self).flatMap { identifier in
                    identifier.moduleSelector?.moduleName.text == "Swift" ? identifier.name.text : nil
                }
            if let qualified, nonescapable.contains(qualified) {
                return "`\(signature.selector)` takes a `\(parameter.type.trimmedDescription)`, which is nonescapable; an operation's input is an owned value"
            }
            return nil
        }

        static func refusals(
            of signature: Operation.Signature,
            named name: String,
            owner: TypeSyntax,
            symbols: Set<String>
        ) -> [String] {
            var reasons: [String] = []
            if signature.isRethrowing {
                reasons.append("`\(signature.selector)` is `rethrows`; an operation's input stores the closure, so state its failure")
            }
            if reserved.contains(name.filter { $0 != "`" }) {
                reasons.append("`\(signature.selector)` would be the symbol `\(name)`, a name Swift reserves; rename the operation")
            }
            if owner.firstToken(viewMode: .sourceAccurate)?.text == name {
                reasons.append("`\(signature.selector)` would be the symbol `\(name)`, which hides the type that holds it; rename the operation")
            }
            let parameters = signature.parameters.map(\.type)
            let types = parameters + [signature.output] + (signature.failure.map { [$0] } ?? [])
            if types.contains(where: { $0.tokens(viewMode: .sourceAccurate).contains { $0.tokenKind == .keyword(.Self) } }) {
                reasons.append("`\(signature.selector)` refers to `Self`, which would mean the symbol; write the type")
            }
            var captured = symbols.union(["Owner"])
            if let tuple = signature.output.as(TupleTypeSyntax.self), tuple.elements.first?.firstName != nil {
                captured.formUnion(["Label", "Value"])
            }
            var bare: [String] = []
            for type in types { Self.collectBareNames(in: Syntax(type), into: &bare) }
            bare.removeAll { !captured.contains($0) }
            if !signature.parameters.contains(where: \.transfers) {
                var inParameters: [String] = []
                for type in parameters { Self.collectBareNames(in: Syntax(type), into: &inParameters) }
                bare += inParameters.filter { $0 == "Parameters" }
            }
            for type in Set(bare).sorted() {
                reasons.append(
                    "`\(signature.selector)` names `\(type)`, which the symbols also declare; write it with its module or enclosing type"
                )
            }
            return reasons
        }

        static func collectBareNames(in node: Syntax, into names: inout [String]) {
            if let identifier = node.as(IdentifierTypeSyntax.self), identifier.moduleSelector == nil {
                names.append(identifier.name.text)
                if let clause = identifier.genericArgumentClause, identifier.name.text != "Application" {
                    collectBareNames(in: Syntax(clause), into: &names)
                }
            } else if let member = node.as(MemberTypeSyntax.self) {
                guard member.name.text != "Application", let clause = member.genericArgumentClause else { return }
                collectBareNames(in: Syntax(clause), into: &names)
            } else {
                for child in node.children(viewMode: .sourceAccurate) { collectBareNames(in: child, into: &names) }
            }
        }

        static func unwrapped(_ type: TypeSyntax) -> TypeSyntax {
            if let tuple = type.as(TupleTypeSyntax.self), tuple.elements.count == 1, let only = tuple.elements.first {
                return unwrapped(only.type)
            }
            return type
        }

        static func declaresFunction(_ conditional: IfConfigDeclSyntax) -> Bool {
            conditional.tokens(viewMode: .sourceAccurate).contains { $0.tokenKind == .keyword(.func) }
        }

        static let reserved: Set<String> = ["Any", "Protocol", "Self", "Type"]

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

    extension Operation.Analysis: Swift.Sendable {}

    @available(*, unavailable, message: "it holds syntax nodes, which compare by identity, so equal source would compare unequal")
    extension Operation.Analysis: Swift.Hashable {}
#endif
