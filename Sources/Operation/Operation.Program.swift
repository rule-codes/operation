import _Concurrency

extension Operation {
    public enum Program<Call: Operation.Coproduct, Output, Failure: Swift.Error> {
        case done(Output)
        case failed(Failure)
        case step(any Operation.Step<Call, Output, Failure>)
    }
}

extension Operation.Program {
    public static func call<Index: Operation.Composed>(
        _ operation: Index.Type,
        _ input: Index.Input,
        then next: @escaping (Result<Index.Output, Index.Failure>) -> Self
    ) -> Self
    where Index.Call == Call, Index.Input: Copyable, Index.Output: Copyable {
        .step(Operation.Program.Calling<Index>(input: input, next: next))
    }

    public static func call<Index: Operation.Composed>(
        _ operation: Index.Type,
        _ input: Index.Input
    ) -> Self
    where Index.Call == Call, Index.Input: Copyable, Index.Output == Output, Index.Failure == Failure {
        .call(operation, input) { result in
            switch result {
            case .success(let output): .done(output)
            case .failure(let failure): .failed(failure)
            }
        }
    }

    public func flatMap<Next>(
        _ transform: @escaping (Output) -> Operation.Program<Call, Next, Failure>
    ) -> Operation.Program<Call, Next, Failure> {
        switch self {
        case .done(let output): transform(output)
        case .failed(let failure): .failed(failure)
        case .step(let step): .step(step.then(transform))
        }
    }

    public func map<Next>(_ transform: @escaping (Output) -> Next) -> Operation.Program<Call, Next, Failure> {
        flatMap { .done(transform($0)) }
    }

    public func run(
        on owner: Call.Owner,
        tracing trace: (Call) -> Void = { _ in }
    ) async throws(Failure) -> Output {
        var program = self
        while true {
            switch program {
            case .done(let output):
                return output

            case .failed(let failure):
                throw failure

            case .step(let step):
                trace(step.call)
                program = await step.run(on: owner)
            }
        }
    }
}
