#if Syntax
    public import SwiftSyntax

    extension Operation.Analysis.Symbol {
        // UNFROZEN: a record of one input that gains fields as the macro learns more.
        public struct Input {
            public let parameter: Operation.Signature.Parameter
            public let type: TypeSyntax
        }
    }

    extension Operation.Analysis.Symbol.Input: Swift.Sendable {}
#endif
