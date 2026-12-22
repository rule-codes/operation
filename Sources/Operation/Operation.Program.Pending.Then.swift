import _Concurrency

extension Operation.Program.Pending {
    final class Then<Next>: Operation.Continuation {
        private var advance: ((Call.Owner) async -> Operation.Program<Call, Output, Failure>)?
        private let transform: (Output) -> Operation.Program<Call, Next, Failure>

        init(
            _ pending: Operation.Program<Call, Output, Failure>.Pending,
            _ transform: @escaping (Output) -> Operation.Program<Call, Next, Failure>
        ) {
            self.advance = pending.advance
            self.transform = transform
            super.init(after: pending.continuation)
        }

        deinit {
            advance = nil
        }
    }
}

extension Operation.Program.Pending.Then {
    func run(on owner: Call.Owner) async -> Operation.Program<Call, Next, Failure> {
        guard let advance else { preconditionFailure("a continuation ran after its release") }
        return await advance(owner).flatMap(transform)
    }
}
