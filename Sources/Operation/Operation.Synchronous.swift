extension Operation {
    public protocol Synchronous: Operable {
        static func run(_ owner: Owner, _ input: consuming Input) throws(Failure) -> Output
    }
}
