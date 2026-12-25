#if Syntax
    public import SwiftSyntax
    public import Algebra_Shape_Syntax

    extension Operation.Analysis {
        // UNFROZEN: a record of one requirement that gains fields as the macro learns more.
        public struct Symbol {
            public let signature: Operation.Signature
            public let name: String
            public let variant: String?
            public let isPrimary: Bool
            public let inputs: [Input]
            public let output: TypeSyntax
            public let failure: TypeSyntax

            public let refusals: [String]
        }
    }

    extension Operation.Analysis.Symbol {
        public var `case`: String {
            guard !name.hasPrefix("`") else { return name }
            let bare = "\(name.prefix(1).lowercased())\(name.dropFirst())"
            return variant == nil && signature.name.text.hasPrefix("`") ? "`\(bare)`" : bare
        }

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

        public func parameter(owner: String) -> String {
            "\(transfers ? "consuming " : "")\(input(owner: owner))"
        }

        public var construction: String { signature.construction }

        public var effects: String {
            signature.effects.map { " \($0.trimmedDescription)" } ?? ""
        }

        public var prefix: String {
            (signature.isThrowing ? "try " : "")
                + (signature.effects?.asyncSpecifier != nil ? "await " : "")
        }
    }

    extension Operation.Analysis.Symbol: Swift.Sendable {}

    @available(*, unavailable, message: "it holds syntax nodes, which compare by identity, so equal source would compare unequal")
    extension Operation.Analysis.Symbol: Swift.Hashable {}
#endif
