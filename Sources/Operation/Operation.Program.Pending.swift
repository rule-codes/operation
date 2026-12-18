import _Concurrency

extension Operation.Program {
    public struct Pending {
        public let call: Call
        let advance: (Call.Owner) async -> Operation.Program<Call, Output, Failure>

        public init(
            call: Call,
            advance: @escaping (Call.Owner) async -> Operation.Program<Call, Output, Failure>
        ) {
            self.call = call
            self.advance = advance
        }
    }
}

extension Operation.Program.Pending {
    public func run(on owner: Call.Owner) async -> Operation.Program<Call, Output, Failure> {
        await advance(owner)
    }

    public func then<Next>(
        _ transform: @escaping (Output) -> Operation.Program<Call, Next, Failure>
    ) -> Operation.Program<Call, Next, Failure>.Pending {
        let advance = self.advance
        return .init(call: call) { owner in await advance(owner).flatMap(transform) }
    }
}
