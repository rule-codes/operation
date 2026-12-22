import _Concurrency

extension Operation.Program {
    public struct Pending {
        public let call: Call
        let advance: (Call.Owner) async -> Operation.Program<Call, Output, Failure>
        let continuation: Operation.Continuation?

        public init(
            call: Call,
            advance: @escaping (Call.Owner) async -> Operation.Program<Call, Output, Failure>
        ) {
            self.call = call
            self.advance = advance
            self.continuation = nil
        }
    }
}

extension Operation.Program.Pending {
    private init<Previous>(
        call: Call,
        then: Operation.Program<Call, Previous, Failure>.Pending.Then<Output>
    ) {
        self.call = call
        self.advance = then.run
        self.continuation = then
    }

    public func run(on owner: Call.Owner) async -> Operation.Program<Call, Output, Failure> {
        await advance(owner)
    }

    public func then<Next>(
        _ transform: @escaping (Output) -> Operation.Program<Call, Next, Failure>
    ) -> Operation.Program<Call, Next, Failure>.Pending {
        .init(call: call, then: Then<Next>(self, transform))
    }
}
