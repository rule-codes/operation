#if Syntax
    import SwiftParser
    public import SwiftSyntax
    public import Algebra_Shape_Syntax

    extension Operation {
        // UNFROZEN: a record of a function declaration whose fields are still being designed.
        public struct Signature {
            public let declaration: FunctionDeclSyntax
            public let name: TokenSyntax
            public let selector: String

            public let mangled: String
            public var storage: String
            public let parameters: [Parameter]
            public let closure: TypeSyntax

            public let output: TypeSyntax
            public let isVoid: Bool

            public let failure: TypeSyntax?

            public let isUntypedThrows: Bool
            public let isRethrowing: Bool

            public init(_ declaration: FunctionDeclSyntax) {
                let parameters = declaration.signature.parameterClause.parameters.map { parameter in
                    let value = Self.value(of: parameter)
                    let name = Self.escaped(parameter.secondName ?? parameter.firstName)
                    let reference = DeclReferenceExprSyntax(baseName: name)
                    return Parameter(
                        declaration: parameter,
                        name: name,
                        type: parameter.ellipsis == nil
                            ? value.type
                            : TypeSyntax(ArrayTypeSyntax(element: value.type)),
                        convention: value.convention,
                        isEscaping: value.isEscaping,
                        forwarding: value.convention == .inout
                            ? ExprSyntax(InOutExprSyntax(expression: reference))
                            : ExprSyntax(reference),
                        owned: value.convention == .borrowing
                            ? ExprSyntax(
                                CopyExprSyntax(
                                    copyKeyword: .keyword(.copy, trailingTrivia: .space),
                                    expression: reference
                                )
                            )
                            : ExprSyntax(reference)
                    )
                }
                let output =
                    declaration.signature.returnClause?.type
                    ?? TypeSyntax(IdentifierTypeSyntax(name: .identifier("Void")))
                let effectSpecifiers = declaration.signature.effectSpecifiers
                let throwsClause = effectSpecifiers?.throwsClause
                let closureParameters = parameters.enumerated().map { offset, parameter in
                    TupleTypeElementSyntax(
                        type: Self.stored(parameter.declaration.type),
                        ellipsis: parameter.declaration.ellipsis,
                        trailingComma: offset == parameters.indices.last ? nil : .commaToken(trailingTrivia: .space)
                    )
                }
                let typeEffects = effectSpecifiers.flatMap { effects in
                    effects.asyncSpecifier == nil && effects.throwsClause == nil
                        ? nil
                        : TypeEffectSpecifiersSyntax(
                            asyncSpecifier: effects.asyncSpecifier,
                            throwsClause: effects.throwsClause
                        )
                }
                let labels = declaration.signature.parameterClause.parameters.map { parameter in
                    parameter.firstName.tokenKind == .wildcard
                        ? (parameter.secondName ?? parameter.firstName).text
                        : parameter.firstName.text
                }

                self.declaration = declaration
                name = declaration.name
                selector = "\(declaration.name.text)(\(labels.map { "\($0):" }.joined()))"
                mangled = ([declaration.name.text] + labels)
                    .map { $0 == "_" ? $0 : $0.split(separator: "_", omittingEmptySubsequences: false).joined(separator: "__") }
                    .joined(separator: "_")
                storage = mangled
                self.parameters = parameters
                closure = TypeSyntax(
                    FunctionTypeSyntax(
                        parameters: TupleTypeElementListSyntax(closureParameters),
                        rightParen: .rightParenToken(trailingTrivia: .space),
                        effectSpecifiers: typeEffects,
                        returnClause: ReturnClauseSyntax(arrow: .arrowToken(trailingTrivia: .space), type: Self.stored(output))
                    )
                )
                self.output = output
                isVoid = Self.isVoid(output)
                failure = throwsClause?.type
                isUntypedThrows = throwsClause != nil && throwsClause?.type == nil
                isRethrowing = throwsClause?.throwsSpecifier.tokenKind == .keyword(.rethrows)
            }
        }
    }

    extension Operation.Signature {
        public var algebra: Algebra.Shape.Operation {
            Algebra.Shape.Operation(
                selector,
                input: .product(parameters.map { Algebra.Shape.Syntax.Expression($0.type, parameters: []).algebra }),
                output: isVoid ? .unit : Algebra.Shape.Syntax.Expression(output, parameters: []).algebra,
                effect: effects.map { .init($0.trimmedDescription, scope: ["Swift", "Effects"]) }
            )
        }

        public var effects: FunctionEffectSpecifiersSyntax? { declaration.signature.effectSpecifiers }

        public static func label(_ name: TokenSyntax) -> String {
            let text = name.text
            guard text.first == "`" else { return text }
            let inner = String(text.dropFirst().dropLast())
            let plain = inner.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" }
            return plain && !["inout", "let", "var"].contains(inner) ? inner : text
        }

        public var construction: String {
            parameters.map { parameter in
                let first = parameter.declaration.firstName
                let label = first.tokenKind == .wildcard ? "" : "\(Self.label(first)): "
                return "\(label)\(parameter.owned.trimmedDescription)"
            }.joined(separator: ", ")
        }

        public var isThrowing: Bool {
            guard effects?.throwsClause != nil else { return false }
            if let name = failure?.as(IdentifierTypeSyntax.self) {
                return name.genericArgumentClause != nil || name.name.text != "Never"
            }
            if let member = failure?.as(MemberTypeSyntax.self), member.genericArgumentClause == nil {
                return member.name.text != "Never" || member.baseType.as(IdentifierTypeSyntax.self)?.name.text != "Swift"
            }
            return true
        }

        public var invocation: ExprSyntax {
            let member = MemberAccessExprSyntax(
                base: DeclReferenceExprSyntax(baseName: .keyword(.self)),
                declName: DeclReferenceExprSyntax(baseName: .identifier("_\(storage)"))
            )
            let callee = TupleExprSyntax(
                elements: LabeledExprListSyntax([LabeledExprSyntax(expression: member)])
            )
            let arguments = parameters.enumerated().map { offset, parameter in
                LabeledExprSyntax(
                    expression: parameter.forwarding,
                    trailingComma: offset == parameters.indices.last ? nil : .commaToken(trailingTrivia: .space)
                )
            }
            var invocation = ExprSyntax(
                FunctionCallExprSyntax(
                    calledExpression: callee,
                    leftParen: .leftParenToken(),
                    arguments: LabeledExprListSyntax(arguments),
                    rightParen: .rightParenToken()
                )
            )
            if effects?.asyncSpecifier != nil {
                invocation = ExprSyntax(
                    AwaitExprSyntax(awaitKeyword: .keyword(.await, trailingTrivia: .space), expression: invocation)
                )
            }
            if isThrowing {
                invocation = ExprSyntax(
                    TryExprSyntax(tryKeyword: .keyword(.try, trailingTrivia: .space), expression: invocation)
                )
            }
            return invocation
        }

        private static func value(
            of parameter: FunctionParameterSyntax
        ) -> (type: TypeSyntax, convention: Convention, isEscaping: Bool) {
            guard var attributed = parameter.type.as(AttributedTypeSyntax.self) else {
                return (optional(parameter.type), .value, false)
            }
            var convention = Convention.value
            for specifier in attributed.specifiers {
                guard let simple = specifier.as(SimpleTypeSpecifierSyntax.self) else {
                    convention = .unsupported
                    break
                }
                switch simple.specifier.tokenKind {
                case .keyword(.borrowing), .identifier("__shared"):
                    convention = .borrowing

                case .keyword(.consuming), .identifier("__owned"):
                    convention = .consuming

                case .keyword(.sending):
                    convention = .sending

                case .keyword(.inout):
                    convention = .inout

                default:
                    convention = .unsupported
                }
            }
            attributed.specifiers = []
            let stored = attributed.attributes.filter {
                $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription != "escaping"
            }
            let isEscaping = stored.count != attributed.attributes.count
            attributed.attributes = stored
            return (stored.isEmpty ? attributed.baseType : TypeSyntax(attributed), convention, isEscaping)
        }

        private static func stored(_ type: TypeSyntax) -> TypeSyntax {
            if let unwrapped = type.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
                return TypeSyntax(OptionalTypeSyntax(wrappedType: unwrapped.wrappedType.trimmed))
            }
            if var attributed = type.as(AttributedTypeSyntax.self) {
                attributed.baseType = stored(attributed.baseType)
                return TypeSyntax(attributed.trimmed)
            }
            return type.leadingTrivia.isEmpty && type.trailingTrivia.isEmpty ? type : type.trimmed
        }

        static func optional(_ type: TypeSyntax) -> TypeSyntax {
            guard let unwrapped = type.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) else { return type }
            return TypeSyntax(OptionalTypeSyntax(wrappedType: unwrapped.wrappedType.trimmed))
        }

        static let contextual: Set<String> = ["await", "consume", "copy", "discard", "each", "unsafe"]

        static func escaped(_ name: TokenSyntax) -> TokenSyntax {
            guard name.tokenKind != .wildcard, name.text.first != "`",
                contextual.contains(name.text) || !name.text.isValidSwiftIdentifier(for: .variableName)
            else { return name }
            return .identifier("`\(name.text)`")
        }

        private static func isVoid(_ type: TypeSyntax) -> Bool {
            if let tuple = type.as(TupleTypeSyntax.self) {
                guard let only = tuple.elements.first else { return true }
                return tuple.elements.count == 1 && only.firstName == nil && isVoid(only.type)
            }
            if let member = type.as(MemberTypeSyntax.self) {
                return member.name.text == "Void" && member.baseType.trimmedDescription == "Swift"
            }
            return type.as(IdentifierTypeSyntax.self)?.name.text == "Void"
        }
    }

    extension Operation.Signature: Swift.Sendable {}

    @available(*, unavailable, message: "it holds syntax nodes, which compare by identity, so equal source would compare unequal")
    extension Operation.Signature: Swift.Hashable {}
#endif
