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

    extension Operation.Signature.Convention {
        var isBorrowing: Bool {
            if case .borrowing = self { true } else { false }
        }

        var isInout: Bool {
            if case .inout = self { true } else { false }
        }
    }
#endif
