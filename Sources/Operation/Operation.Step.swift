import _Concurrency

extension Operation {
    public protocol Step<Call, Output, Failure> {
        associatedtype Call: Operation.Coproduct
        associatedtype Output
        associatedtype Failure: Swift.Error

        var call: Call { get }

        func run(on owner: Call.Owner) async -> Operation.Program<Call, Output, Failure>
    }
}
