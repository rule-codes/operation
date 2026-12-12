extension Operation {
    public protocol Named: Symbol, ~Copyable, ~Escapable {
        static var name: String { get }
    }
}
