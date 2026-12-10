extension Operation {
    public protocol Parameterized {
        associatedtype Parameters

        init(parameters: Parameters)

        var parameters: Parameters { get }
    }
}
