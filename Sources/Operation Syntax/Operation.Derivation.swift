#if Syntax
    public import SwiftSyntax
    import SwiftSyntaxBuilder
    import Algebra_Shape_Macro_Support

    extension Operation {
        @frozen public enum Derivation {
            public static func peers(
                of analysis: Analysis,
                inputAttributes: [AttributeSyntax] = [],
                inputConformances: [String] = [],
                conformances: (Analysis.Symbol) -> [String] = { _ in [] },
                members: (Analysis.Symbol) -> [DeclSyntax] = { _ in [] }
            ) -> [DeclSyntax] {
                let reasons = analysis.diagnostics + Self.diagnostics(of: analysis)
                guard reasons.isEmpty else {
                    return [DeclSyntax(stringLiteral: "#error(\(String(reflecting: reasons.joined(separator: "; "))))")]
                }
                do throws(Algebra.Shape.Failure) {
                    return try derive(
                        analysis,
                        inputAttributes: inputAttributes,
                        inputConformances: inputConformances,
                        conformances: conformances,
                        members: members
                    )
                } catch {
                    return [DeclSyntax(stringLiteral: "#error(\(String(reflecting: String(describing: error))))")]
                }
            }

            private static func derive(
                _ analysis: Analysis,
                inputAttributes: [AttributeSyntax],
                inputConformances: [String],
                conformances: (Analysis.Symbol) -> [String],
                members: (Analysis.Symbol) -> [DeclSyntax]
            ) throws(Algebra.Shape.Failure) -> [DeclSyntax] {
                let access = access(of: analysis.declaration)
                let owner = analysis.owner.trimmedDescription
                var declarations: [DeclSyntax] = []
                for operation in try analysis.algebra.operations {
                    guard let symbol = analysis.symbols.first(where: { $0.case == operation.name }) else {
                        throw Algebra.Shape.Failure("missing Swift representation for operation")
                    }
                    let labels = Self.labels(of: symbol)
                    let conformance = (["Operation::Operation.Symbol"] + (labels == nil ? [] : ["Operation::Operation.Labelled"]) + conformances(symbol)).joined(separator: ", ")
                    declarations.append(
                        DeclSyntax(
                            stringLiteral: """
                                \(access)enum \(symbol.name): \(conformance) {
                                    \(access)typealias Owner = \(owner)
                                \(inputAttributes.map(\.trimmedDescription).joined(separator: "\n"))
                                \(try input(of: symbol, domain: operation.input, access: access, conformances: inputConformances))

                                    \(access)typealias Output = \(symbol.output.trimmedDescription)
                                    \(access)typealias Failure = \(symbol.failure.trimmedDescription)
                                    \(access)typealias Application = Operation::Operation.Application<Self>

                                \(labels.map { Self.labelled($0, access: access) } ?? "")
                                \(members(symbol).map(\.trimmedDescription).joined(separator: "\n"))
                                }
                                """
                        )
                    )
                }
                return declarations
            }

            private static func labels(of symbol: Analysis.Symbol) -> (labels: [String], value: String)? {
                guard let tuple = symbol.output.as(TupleTypeSyntax.self), let value = tuple.elements.first?.type.trimmedDescription else { return nil }
                let labels = tuple.elements.compactMap { $0.firstName?.text }
                guard labels.count == tuple.elements.count, tuple.elements.allSatisfy({ $0.type.trimmedDescription == value }) else { return nil }
                return (labels, value)
            }

            private static func labelled(_ labels: (labels: [String], value: String), access: String) -> String {
                """
                    \(access)enum Label: Swift.CaseIterable, Swift.Hashable {
                        case \(labels.labels.joined(separator: ", "))
                    }
                    \(access)typealias Value = \(labels.value)
                    \(access)static func value(of output: Output, at label: Label) -> Value {
                        switch label {
                        \(labels.labels.map { "case .\($0): output.\($0)" }.joined(separator: "\n"))
                        }
                    }
                """
            }

            private static func input(
                of symbol: Analysis.Symbol,
                domain: Algebra.Shape.Expression,
                access: String,
                conformances: [String]
            ) throws(Algebra.Shape.Failure) -> String {
                let forwarding =
                    symbol.inputs.count == 1 && !symbol.transfers
                    ? """

                        \(symbol.inputs[0].parameter.name.text == "fieldValue" ? "" : "\(access)var fieldValue: \(symbol.inputs[0].type.trimmedDescription) { \(symbol.inputs[0].parameter.name.text) }")

                        \(access)subscript<Member>(dynamicMember keyPath: Swift.KeyPath<\(symbol.inputs[0].type.trimmedDescription), Member>) -> Member {
                            \(symbol.inputs[0].parameter.name.text)[keyPath: keyPath]
                        }

                        \(access)subscript<Member>(dynamicMember keyPath: Swift.WritableKeyPath<\(symbol.inputs[0].type.trimmedDescription), Member>) -> Member {
                            get { \(symbol.inputs[0].parameter.name.text)[keyPath: keyPath] }
                            set { \(symbol.inputs[0].parameter.name.text)[keyPath: keyPath] = newValue }
                        }
                    """
                    : ""
                let names = symbol.inputs.map(\.parameter.name.text)
                let positioned = !symbol.transfers && !names.contains("parameters")
                let inherited =
                    (symbol.transfers
                        ? ["~Copyable"]
                        : (symbol.inputs.count == 1 ? ["Operation::Operation.Unary"] : [])
                            + (positioned ? ["Operation::Operation.Parameterized"] : []))
                    + conformances
                let nested = symbol.inputs.reduce("Swift.Void") { "(\($0), \($1.type.trimmedDescription))" }
                let positional =
                    !positioned
                    ? ""
                    : """

                        \(access)typealias Parameters = \(nested)

                        \(access)init(parameters _parameters: Parameters) {
                            \(zip(names.reversed(), 0...).map { "self.\($0) = _parameters\(String(repeating: ".0", count: $1)).1" }.joined(separator: "\n"))
                        }

                        \(access)var parameters: Parameters {
                            \(names.reduce("()") { "(\($0), \($1))" })
                        }
                    """
                let header =
                    (!symbol.transfers && symbol.inputs.count == 1 ? "@dynamicMemberLookup\n" : "")
                    + "\(access)struct Input" + (inherited.isEmpty ? "" : ": " + inherited.joined(separator: ", ")) + " {"
                guard case .product(let factors) = domain, factors.count == symbol.inputs.count else {
                    throw Algebra.Shape.Failure("operation input representation must match its product domain")
                }
                do {
                    let inputRecord = try Algebra.Shape.Record(zip(symbol.inputs, factors).map { .init($0.parameter.name.text, $1) })
                    let record = try Algebra.Shape.Syntax.Record(inputRecord) { coordinate throws(Algebra.Shape.Failure) in
                        guard let input = symbol.inputs.first(where: { $0.parameter.name.text == coordinate.name }) else {
                            throw Algebra.Shape.Failure("missing Swift representation for input")
                        }
                        let declaration = input.parameter.declaration
                        let label = declaration.firstName.tokenKind == .wildcard ? "_" : declaration.firstName.text
                        let type = input.type.trimmedDescription
                        return .init(
                            input.parameter.name.text,
                            type: type,
                            label: label,
                            argument: input.parameter.transfers ? "consuming \(type)" : type
                        )
                    }
                    let fields = record.declarations(access: access).joined(separator: "\n")
                    let initializer = try record.initializer(access: access)
                    let unary: String
                    if symbol.inputs.count == 1, !symbol.transfers,
                        symbol.inputs[0].parameter.declaration.firstName.tokenKind != .wildcard
                    {
                        let local = symbol.inputs[0].parameter.name.text
                        unary = """

                                \(access)init(_ field: \(symbol.inputs[0].type.trimmedDescription)) {
                                    self.\(local) = field
                                }
                            """
                    } else {
                        unary = ""
                    }
                    return """
                        \(header)
                        \(fields)

                            \(initializer)
                        \(unary)\(forwarding)\(positional)
                        }
                        """
                } catch {
                    throw Algebra.Shape.Failure(String(describing: error))
                }
            }

            public static func access(of declaration: ProtocolDeclSyntax) -> String {
                for modifier in declaration.modifiers {
                    switch modifier.name.tokenKind {
                    case .keyword(.public), .keyword(.package), .keyword(.fileprivate):
                        return "\(modifier.name.text) "

                    case .keyword(.private):
                        return "fileprivate "

                    default:
                        continue
                    }
                }
                return ""
            }
        }
    }

    extension Operation.Derivation {
        public static func diagnostics(of analysis: Operation.Analysis) -> [String] {
            var reasons: [String] = []
            var seen: Set<String> = []
            for symbol in analysis.symbols {
                if !seen.insert(symbol.name).inserted {
                    reasons.append("`\(symbol.signature.selector)` and another operation would both be the symbol `\(symbol.name)`")
                }
                reasons += symbol.refusals
            }
            return reasons
        }
    }
#endif
