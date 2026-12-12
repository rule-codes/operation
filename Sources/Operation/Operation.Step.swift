import _Concurrency

extension Operation {
    public protocol Step<Call, Output, Failure> {
        associatedtype Call: Operation.Coproduct
        associatedtype Output
        associatedtype Failure: Swift.Error

        var call: Call { get }

        func run(on owner: Call.Owner) async -> Operation.Program<Call, Output, Failure>

        func then<Next>(
            _ transform: @escaping (Output) -> Operation.Program<Call, Next, Failure>
        ) -> any Operation.Step<Call, Next, Failure>
    }
}
