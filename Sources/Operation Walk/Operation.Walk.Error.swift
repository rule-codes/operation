#if Walk
    public import Operation

    extension Operation.Walk {
        public enum Error: Swift.Error, Equatable {
            case cycle
            case items
            case pages
        }
    }
#endif
