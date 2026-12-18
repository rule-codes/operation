import _Concurrency

extension Operation.Program {
    public struct Calling<Index: Operation.Composed>: Operation.Step
    where Index.Call == Call, Index.Input: Copyable, Index.Output: Copyable {
        public let input: Index.Input
        public let next: (() throws(Index.Failure) -> Index.Output) -> Operation.Program<Call, Output, Failure>

        public init(
            input: Index.Input,
            next: @escaping (() throws(Index.Failure) -> Index.Output) -> Operation.Program<Call, Output, Failure>
        ) {
            self.input = input
            self.next = next
        }
    }
}

extension Operation.Program.Calling {
    public var call: Call { Index.call(input) }

    public func run(on owner: Call.Owner) async -> Operation.Program<Call, Output, Failure> {
        do throws(Index.Failure) {
            let output = try await Index.run(owner, input)
            return next { output }
        } catch {
            return next { () throws(Index.Failure) -> Index.Output in throw error }
        }
    }

    public func then<Next>(
        _ transform: @escaping (Output) -> Operation.Program<Call, Next, Failure>
    ) -> Operation.Program<Call, Next, Failure>.Pending {
        let next = self.next
        return Operation.Program<Call, Next, Failure>.Calling<Index>(input: input) { next($0).flatMap(transform) }.pending
    }

    public var pending: Operation.Program<Call, Output, Failure>.Pending {
        let calling = self
        return .init(call: call) { owner in await calling.run(on: owner) }
    }
}
