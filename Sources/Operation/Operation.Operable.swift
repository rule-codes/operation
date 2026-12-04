import _Concurrency

extension Operation {
    public protocol Operable: Symbol where Input: Escapable, Output: Escapable, Failure: Swift.Error {
        static func run(_ owner: Owner, _ input: consuming Input) async throws(Failure) -> Output
    }
}
