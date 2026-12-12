#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Operation
    import Operation_Walk
    import Testing

    private struct Listing: Operation.Page {
        typealias Input = Int

        let elements: [Int]

        func next(after input: Int) -> Int? { input < 1 ? input + 1 : nil }
    }

    private struct Request: Operation.Unary {
        let field: Int

        init(_ field: Int) { self.field = field }
    }

    private enum Pages: Operation.Operable {
        typealias Input = Request
        typealias Output = Listing
        typealias Failure = Never
        typealias Owner = Int

        static func run(_ owner: Int, _ input: consuming Request) async -> Listing {
            Listing(elements: [input.field])
        }
    }

    extension Allocations {
        @Test
        func `Operable walk by hand`() {
            Self.record("Operation.Operable.walk(on:from:limit:)", expected: 8) { () async in
                guard let limit = Operation.Walk.Limit(pages: 4, items: 10) else { return }
                do {
                    Benchmark.consume(try await Pages.walk(on: 0, from: 0, limit: limit))
                } catch {
                    Benchmark.consume(0)
                }
            }
        }
    }
#endif
