import _Concurrency

extension Operation {
    public protocol Coproduct: ~Copyable, ~Escapable {
        associatedtype Cases
        associatedtype Owner
        associatedtype Failure: Swift.Error = Never

        static var cases: Cases { get }

        static func run(_ owner: Owner, _ call: consuming Self) async throws(Failure)
    }
}
