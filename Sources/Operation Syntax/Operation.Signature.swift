#if Syntax
    public import SwiftSyntax
    public import Algebra_Shape_Macro_Support

    extension Operation {
        // UNFROZEN: a record of a function declaration whose fields are still being designed.
        public struct Signature {
            // UNFROZEN: a list of parameter conventions that grows with the language.
            public enum Convention {
                case value
                case borrowing
                case consuming
                case sending
                case `inout`
                case unsupported
            }

            // UNFROZEN: a record of a parameter whose fields are still being designed.
            public struct Parameter {
                public let declaration: FunctionParameterSyntax
                public let name: TokenSyntax

                @available(*, deprecated, renamed: "name")
                public var localName: TokenSyntax { name }

                public let type: TypeSyntax

                @available(*, deprecated, renamed: "type")
                public var valueType: TypeSyntax { type }

                @available(*, deprecated, message: "rewrite: declaration.type")
                public var closureType: TypeSyntax { declaration.type }

                public let convention: Convention
                public let forwarding: ExprSyntax

                @available(*, deprecated, renamed: "forwarding")
                public var forwardingExpression: ExprSyntax { forwarding }

                public let owned: ExprSyntax

                @available(*, deprecated, renamed: "owned")
                public var ownedExpression: ExprSyntax { owned }
            }

            public let declaration: FunctionDeclSyntax
            public let name: TokenSyntax
            public let selector: String

            @available(*, deprecated, renamed: "selector")
            public var fullName: String { selector }

            public let mangled: String
            public var storage: String
            public let parameters: [Parameter]
            public let closure: TypeSyntax

            @available(*, deprecated, renamed: "closure")
            public var closureType: TypeSyntax { closure }

            public let output: TypeSyntax
            public let isVoid: Bool

            @available(*, deprecated, renamed: "isVoid")
            public var returnsVoid: Bool { isVoid }

            public let failure: TypeSyntax?

            @available(*, deprecated, renamed: "failure")
            public var thrownError: TypeSyntax? { failure }

            public let isUntypedThrows: Bool
            public let isRethrowing: Bool

            public init(_ declaration: FunctionDeclSyntax) {
                let parameters = declaration.signature.parameterClause.parameters.map { parameter in
                    let value = Self.value(of: parameter)
                    let name = parameter.secondName ?? parameter.firstName
                    let reference = DeclReferenceExprSyntax(baseName: name)
                    return Parameter(
                        declaration: parameter,
                        name: name,
                        type: value.type,
                        convention: value.convention,
                        forwarding: value.convention.isInout
                            ? ExprSyntax(InOutExprSyntax(expression: reference))
                            : ExprSyntax(reference),
                        owned: value.convention.isBorrowing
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
                        type: parameter.declaration.type,
                        trailingComma: offset == parameters.count - 1 ? nil : .commaToken(trailingTrivia: .space)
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
                let outputSpelling = output.trimmedDescription

                self.declaration = declaration
                name = declaration.name
                selector = "\(declaration.name.text)(\(labels.map { "\($0):" }.joined()))"
                mangled = ([declaration.name.text] + labels).joined(separator: "_")
                storage = mangled
                self.parameters = parameters
                closure = TypeSyntax(
                    FunctionTypeSyntax(
                        parameters: TupleTypeElementListSyntax(closureParameters),
                        rightParen: .rightParenToken(trailingTrivia: .space),
                        effectSpecifiers: typeEffects,
                        returnClause: ReturnClauseSyntax(arrow: .arrowToken(trailingTrivia: .space), type: output)
                    )
                )
                self.output = output
                isVoid = outputSpelling == "Void" || outputSpelling == "()"
                failure = throwsClause?.type
                isUntypedThrows = throwsClause != nil && throwsClause?.type == nil
                isRethrowing = throwsClause?.throwsSpecifier.tokenKind == .keyword(.rethrows)
            }
        }
    }

    extension Operation.Signature.Convention {
        var isBorrowing: Bool {
            if case .borrowing = self { true } else { false }
        }

        var isInout: Bool {
            if case .inout = self { true } else { false }
        }
    }

    extension Operation.Signature.Parameter {
        public var label: TokenSyntax {
            declaration.firstName.tokenKind == .wildcard ? name : declaration.firstName
        }

        public var transfers: Bool {
            switch convention {
            case .consuming, .sending:
                true

            default:
                false
            }
        }

        @available(*, deprecated, renamed: "transfers")
        public var transfersOwnership: Bool { transfers }

        public var isInout: Bool {
            if case .inout = convention { true } else { false }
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
                    trailingComma: offset == parameters.count - 1 ? nil : .commaToken(trailingTrivia: .space)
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
            if effects?.throwsClause != nil {
                invocation = ExprSyntax(
                    TryExprSyntax(tryKeyword: .keyword(.try, trailingTrivia: .space), expression: invocation)
                )
            }
            return invocation
        }

        private static func value(
            of parameter: FunctionParameterSyntax
        ) -> (type: TypeSyntax, convention: Convention) {
            guard var attributed = parameter.type.as(AttributedTypeSyntax.self) else {
                return (parameter.type, .value)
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
            return (TypeSyntax(attributed), convention)
        }
    }
#endif
