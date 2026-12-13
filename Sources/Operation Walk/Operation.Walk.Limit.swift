#if Walk
    public import Operation

    extension Operation.Walk {
        public struct Limit: Equatable, Hashable, Sendable {
            public let pages: UInt
            public let items: UInt

            public init?(pages: UInt, items: UInt) {
                guard pages > 0, items > 0 else { return nil }
                self.pages = pages
                self.items = items
            }
        }
    }
#endif
