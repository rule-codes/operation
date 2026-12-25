#if Syntax
    public import SwiftSyntax

    extension Operation.Signature {
        // UNFROZEN: a record of a parameter whose fields are still being designed.
        public struct Parameter {
            public let declaration: FunctionParameterSyntax
            public let name: TokenSyntax

            public let type: TypeSyntax

            public let convention: Convention

            public let isEscaping: Bool
            public let forwarding: ExprSyntax

            public let owned: ExprSyntax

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

        public var isInout: Bool {
            if case .inout = convention { true } else { false }
        }
    }

    extension Operation.Signature.Parameter: Swift.Sendable {}

    @available(*, unavailable, message: "it holds syntax nodes, which compare by identity, so equal source would compare unequal")
    extension Operation.Signature.Parameter: Swift.Hashable {}
#endif
