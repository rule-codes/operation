import _Concurrency

extension Operation.Program {
    public struct Calling<Index: Operation.Composed>: Operation.Step
    where Index.Call == Call, Index.Input: Copyable, Index.Output: Copyable {
        public let input: Index.Input
        public let next: (Result<Index.Output, Index.Failure>) -> Operation.Program<Call, Output, Failure>

        public init(
            input: Index.Input,
            next: @escaping (Result<Index.Output, Index.Failure>) -> Operation.Program<Call, Output, Failure>
        ) {
            self.input = input
            self.next = next
        }
    }
}

extension Operation.Program.Calling {
    public var call: Call { Index.call(input) }

    public func run(on owner: Call.Owner) async -> Operation.Program<Call, Output, Failure> {
        let result: Result<Index.Output, Index.Failure>
        do throws(Index.Failure) {
            result = .success(try await Index.run(owner, input))
        } catch {
            result = .failure(error)
        }
        return next(result)
    }

    public func then<Next>(
        _ transform: @escaping (Output) -> Operation.Program<Call, Next, Failure>
    ) -> any Operation.Step<Call, Next, Failure> {
        let next = self.next
        return Operation.Program<Call, Next, Failure>.Calling<Index>(input: input) { next($0).flatMap(transform) }
    }
}
