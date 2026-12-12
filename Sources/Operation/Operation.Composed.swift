import _Concurrency

extension Operation {
    public protocol Composed: Operable {
        associatedtype Call: ~Copyable, Coproduct where Call.Owner == Owner

        static func call(_ input: consuming Input) -> Call

        static func input(from call: consuming Call) -> Input?
    }
}
