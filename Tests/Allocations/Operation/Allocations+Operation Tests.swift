#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Operation
    import Testing

    private enum Doubling: Operation.Operable {
        typealias Input = Int
        typealias Output = Int
        typealias Failure = Never
        typealias Owner = Int

        static func run(_ owner: Int, _ input: consuming Int) async -> Int { owner * input }
    }

    private enum Command: Operation.Coproduct {
        case double(Int)

        typealias Cases = Void
        typealias Owner = Int

        static var cases: Void { () }

        static func run(_ owner: Int, _ call: consuming Command) async {}
    }

    private enum Twice: Operation.Composed {
        typealias Input = Int
        typealias Output = Int
        typealias Failure = Never
        typealias Owner = Int
        typealias Call = Command

        static func run(_ owner: Int, _ input: consuming Int) async -> Int { owner * input }

        static func call(_ input: consuming Int) -> Command { .double(input) }

        static func input(from call: consuming Command) -> Int? {
            switch call {
            case .double(let value): value
            }
        }
    }

    private typealias Program = Operation.Program<Command, Int, Never>

    extension Allocations {
        private static let application = Operation.Application<Doubling>(3)

        @Test
        func `Application input by hand`() {
            Self.record("Operation._Application.input", expected: 0) { Benchmark.consume(Self.application.input) }
        }

        @Test
        func `Application consume by hand`() {
            Self.record("Operation._Application.consume()", expected: 0) {
                let copy = Self.application
                Benchmark.consume(copy.consume())
            }
        }

        @Test
        func `Application dynamic member by hand`() {
            Self.record("Operation._Application.subscript(dynamicMember:)", expected: 0) {
                Benchmark.consume(Self.application.bitWidth)
            }
        }

        @Test
        func `Application equal by hand`() {
            Self.record("Operation._Application.==(_:_:)", expected: 0) {
                Benchmark.consume(Self.application == Self.application)
            }
        }

        @Test
        func `Application hash by hand`() {
            Self.record("Operation._Application.hash(into:)", expected: 0) {
                var hasher = Hasher()
                Self.application.hash(into: &hasher)
                Benchmark.consume(hasher.finalize())
            }
        }

        @Test
        func `Application run by hand`() {
            Self.record("Operation._Application.run(on:)", expected: 1) { () async in
                Benchmark.consume(await Self.application.run(on: 2))
            }
        }

        // SAFETY: built once and only read.
        nonisolated(unsafe) private static let program = Program.call(Twice.self, 2)
        // SAFETY: built once and only read.
        nonisolated(unsafe) private static let calling = Program.Calling<Twice>(input: 2) { _ in .done(0) }

        @Test
        func `Program call then by hand`() {
            Self.record("Operation.Program.call(_:_:then:)", expected: 0) {
                Benchmark.consume(Program.call(Twice.self, 2) { _ in .done(0) })
            }
        }

        @Test
        func `Program call by hand`() {
            Self.record("Operation.Program.call(_:_:)", expected: 1) {
                Benchmark.consume(Program.call(Twice.self, 2))
            }
        }

        @Test
        func `Program flat map by hand`() {
            Self.record("Operation.Program.flatMap(_:)", expected: 1) {
                Benchmark.consume(Self.program.flatMap { .done($0 + 1) })
            }
        }

        @Test
        func `Program map by hand`() {
            Self.record("Operation.Program.map(_:)", expected: 2) {
                Benchmark.consume(Self.program.map { $0 + 1 })
            }
        }

        @Test
        func `Program run by hand`() {
            Self.record("Operation.Program.run(on:tracing:)", expected: 2) { () async in
                Benchmark.consume(await Self.program.run(on: 3))
            }
        }

        @Test
        func `Calling init by hand`() {
            Self.record("Operation.Program.Calling.init(input:next:)", expected: 0) {
                Benchmark.consume(Program.Calling<Twice>(input: 2) { _ in .done(0) })
            }
        }

        @Test
        func `Calling call by hand`() {
            Self.record("Operation.Program.Calling.call", expected: 0) {
                Benchmark.consume(Self.calling.call)
            }
        }

        @Test
        func `Calling run by hand`() {
            Self.record("Operation.Program.Calling.run(on:)", expected: 1) { () async in
                Benchmark.consume(await Self.calling.run(on: 3))
            }
        }

        @Test
        func `Calling then by hand`() {
            Self.record("Operation.Program.Calling.then(_:)", expected: 1) {
                Benchmark.consume(Self.calling.then { .done($0 + 1) })
            }
        }
    }
#endif
