import _Concurrency

extension Operation {
    public enum Program<Call: Operation.Coproduct, Output, Failure: Swift.Error> {
        case done(Output)
        case failed(Failure)
        case step(Pending)
    }
}

extension Operation.Program {
    public static func call<Index: Operation.Composed>(
        _ operation: Index.Type,
        _ input: Index.Input,
        then next: @escaping (() throws(Index.Failure) -> Index.Output) -> Self
    ) -> Self
    where Index.Call == Call, Index.Input: Copyable, Index.Output: Copyable {
        .step(Operation.Program.Calling<Index>(input: input, next: next).pending)
    }

    public static func call<Index: Operation.Composed>(
        _ operation: Index.Type,
        _ input: Index.Input
    ) -> Self
    where Index.Call == Call, Index.Input: Copyable, Index.Output == Output, Index.Failure == Failure {
        .call(operation, input) { output in
            do throws(Failure) {
                return .done(try output())
            } catch {
                return .failed(error)
            }
        }
    }

    public static func traverse<Elements: Swift.Sequence>(
        _ elements: Elements,
        _ transform: @escaping (Elements.Element) -> Self
    ) -> Operation.Program<Call, [Output], Failure> {
        traverse(remaining: Array(elements)[...], after: [], transform)
    }

    private static func traverse<Element>(
        remaining: ArraySlice<Element>,
        after done: [Output],
        _ transform: @escaping (Element) -> Self
    ) -> Operation.Program<Call, [Output], Failure> {
        var remaining = remaining
        var done = done
        while let first = remaining.popFirst() {
            switch transform(first) {
            case .done(let output):
                done.append(output)

            case .failed(let failure):
                return .failed(failure)

            case .step(let step):
                let rest = remaining
                let before = done
                return .step(step.then { output in traverse(remaining: rest, after: before + [output], transform) })
            }
        }
        return .done(done)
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

    public func failure<Next: Swift.Error>(map transform: @escaping (Failure) -> Next) -> Operation.Program<Call, Output, Next> {
        switch self {
        case .done(let output): .done(output)
        case .failed(let failure): .failed(transform(failure))
        case .step(let step): .step(.init(call: step.call) { owner in await step.run(on: owner).failure(map: transform) })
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
