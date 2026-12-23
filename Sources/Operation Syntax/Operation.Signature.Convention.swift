#if Syntax
    extension Operation.Signature {
        // UNFROZEN: a list of parameter conventions that grows with the language.
        public enum Convention {
            case value
            case borrowing
            case consuming
            case sending
            case `inout`
            case unsupported
        }
    }

    extension Operation.Signature.Convention: Swift.Sendable {}
#endif
