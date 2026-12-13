#if Walk
    public import Operation

    extension Operation.Walk {
        public enum Error: Swift.Error, Sendable, Equatable {
            case cycle
            case items
            case pages
        }
    }
#endif
