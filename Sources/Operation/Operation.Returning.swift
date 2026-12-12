extension Operation {
    public protocol Returning: Symbol, ~Copyable, ~Escapable {
        associatedtype Returned
    }
}
