import Operation_Test_Support
import Testing

extension `Operation Tests` {
    @Suite
    struct `A program of calls is a value` {
        typealias Program<Output> = Operation.Program<`Operation Tests`.`Operation laws hold for their conformers`.Step, Output, Never>

        static func add(_ value: Int) -> Program<Int> { .call(`Operation Tests`.`Operation laws hold for their conformers`.Add.self, value) }
    }
}

extension `Operation Tests`.`A program of calls is a value` {
    @Test(.timeLimit(.minutes(1)))
    func `A one-call program returns what the operation returns, and its trace is that call`() async {
        #expect(await Operation.Laws.unit(`Operation Tests`.`Operation laws hold for their conformers`.Add.self, 3, 4))
    }

    @Test(.timeLimit(.minutes(1)))
    func `A finished value bound to a function is that function's program`() async {
        #expect(await Operation.Laws.identity(left: 2, Self.add, on: 10))
    }

    @Test(.timeLimit(.minutes(1)))
    func `A program bound to done is that program`() async {
        #expect(await Operation.Laws.identity(right: Self.add(2), on: 10))
    }

    @Test(.timeLimit(.minutes(1)))
    func `Binding is associative`() async {
        #expect(await Operation.Laws.associativity(Self.add(1), Self.add, then: { Self.add($0 * 2) }, on: 10))
    }

    @Test(.timeLimit(.minutes(1)))
    func `A step bound to done is that step`() async {
        let step = Program<Int>.Calling<`Operation Tests`.`Operation laws hold for their conformers`.Add>(input: 5) { output in .done(output()) }
        #expect(await Operation.Laws.step(step, on: 1))
    }

    @Test(.timeLimit(.minutes(1)))
    func `A program runs its calls in order, each on the result before it`() async {
        let program = Self.add(1).flatMap { Self.add($0) }.map { $0 * 2 }
        let outcome = await Operation.Laws.outcome(of: program, on: 10)
        #expect(outcome.result == .success(42))
        #expect(outcome.calls == [`Operation Tests`.`Operation laws hold for their conformers`.Step(value: 1), `Operation Tests`.`Operation laws hold for their conformers`.Step(value: 11)])
    }

    @Test(.timeLimit(.minutes(1)))
    func `A long chain of maps runs, and is released without overflowing the stack`() async {
        var program = Self.add(1)
        for _ in 0..<100_000 { program = program.map { $0 + 1 } }
        let outcome = await Operation.Laws.outcome(of: program, on: 10)
        #expect(outcome.result == .success(100_011))
    }

    @Test(.timeLimit(.minutes(1)))
    func `A chain two programs share still runs after one of them is released`() async {
        var shared = Self.add(1)
        for _ in 0..<100_000 { shared = shared.map { $0 + 1 } }
        var first: Program<Int>? = shared.map { $0 * 2 }
        let second = shared.map { $0 * 3 }
        first = nil
        let outcome = await Operation.Laws.outcome(of: second, on: 10)
        #expect(first == nil)
        #expect(outcome.result == .success(300_033))
    }

    @Test(.timeLimit(.minutes(1)))
    func `A traverse runs one program per element, in order, and collects what each gives`() async {
        let outcome = await Operation.Laws.outcome(of: Program<Int>.traverse([1, 2, 3], Self.add), on: 10)
        #expect(outcome.result == .success([11, 12, 13]))
        #expect(outcome.calls.map(\.value) == [1, 2, 3])
    }

    @Test(.timeLimit(.minutes(1)))
    func `A traverse of no element calls nothing`() async {
        let outcome = await Operation.Laws.outcome(of: Program<Int>.traverse([Int](), Self.add), on: 10)
        #expect(outcome.result == .success([]))
        #expect(outcome.calls.isEmpty)
    }

    @Test(.timeLimit(.minutes(1)))
    func `A long traverse of finished values runs without overflowing the stack`() async {
        let program = Program<Int>.traverse(0..<100_000) { .done($0) }
        #expect(await Operation.Laws.outcome(of: program, on: 0).result == .success(Array(0..<100_000)))
    }

    @Test(.timeLimit(.minutes(1)))
    func `An operation's facts hold: its name, its return tag, its synchronous run, its injection`() async {
        #expect(Operation.Laws.named(`Operation Tests`.`Operation laws hold for their conformers`.Add.self))
        #expect(Operation.Laws.returning(`Operation Tests`.`Operation laws hold for their conformers`.Add.self))
        #expect(await Operation.Laws.synchronous(`Operation Tests`.`Operation laws hold for their conformers`.Add.self, 3, 4))
        #expect(Operation.Laws.injection(`Operation Tests`.`Operation laws hold for their conformers`.Add.self, 7))
    }
}

extension `Operation Tests` {
    @Suite
    struct `A failing call hands its failure on` {
        struct Refused: Swift::Error, Equatable {}

        struct Step: Operation.Coproduct {
            typealias Cases = [String]
            typealias Owner = Int

            let value: Int

            static var cases: [String] { ["step"] }

            static func run(_ owner: Int, _ call: consuming Step) async {}
        }

        enum Refuse: Operation.Composed, Operation.Synchronous {
            typealias Input = Int
            typealias Output = Int
            typealias Failure = Refused
            typealias Owner = Int
            typealias Call = Step

            static func run(_ owner: Int, _ input: consuming Int) throws(Refused) -> Int {
                throw Refused()
            }

            static func call(_ input: consuming Int) -> Step { Step(value: input) }

            static func input(from call: consuming Step) -> Int? { call.value }
        }
    }
}

extension `Operation Tests`.`A failing call hands its failure on` {
    struct Lifted: Swift::Error, Equatable {
        let refused: Refused
    }

    @Test(.timeLimit(.minutes(1)))
    func `A program with its failure mapped fails with the mapped one, after the same calls`() async {
        var calls: [Int] = []
        let program = Operation.Program<Step, Int, Refused>.call(Refuse.self, 1).failure(map: Lifted.init)
        await #expect(throws: Lifted(refused: Refused())) { _ = try await program.run(on: 0, tracing: { calls.append($0.value) }) }
        #expect(calls == [1])
    }

    @Test(.timeLimit(.minutes(1)))
    func `A program with its failure mapped gives what it gave before`() async throws {
        let program = Operation.Program<Step, Int, Refused>.done(3).failure(map: Lifted.init)
        #expect(try await program.run(on: 0) == 3)
    }

    @Test(.timeLimit(.minutes(1)))
    func `A traverse stops at the first failure`() async {
        var calls: [Int] = []
        let program = Operation.Program<Step, Int, Refused>.traverse([1, 2, 3]) { .call(Refuse.self, $0) }
        await #expect(throws: Refused()) { _ = try await program.run(on: 0, tracing: { calls.append($0.value) }) }
        #expect(calls == [1])
    }

    @Test(.timeLimit(.minutes(1)))
    func `A program fails with what its call threw, traced or not`() async {
        let program = Operation.Program<Step, Int, Refused>.call(Refuse.self, 1)
        await #expect(throws: Refused()) { _ = try await program.run(on: 0) }
    }
}
