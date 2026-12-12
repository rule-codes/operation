import Operation_Test_Support
import Testing

extension `Operation Tests` {
    @Suite
    struct `A program of calls is a value` {
        typealias Fixture = `Operation Tests`.`Operation laws hold for their conformers`
        typealias Program<Output> = Operation.Program<Fixture.Step, Output, Never>

        static func add(_ value: Int) -> Program<Int> { .call(Fixture.Add.self, value) }
    }
}

extension `Operation Tests`.`A program of calls is a value` {
    @Test
    func `A one-call program returns what the operation returns, and its trace is that call`() async {
        #expect(await Operation.Laws.unit(Fixture.Add.self, 3, 4))
    }

    @Test
    func `A finished value bound to a function is that function's program`() async {
        #expect(await Operation.Laws.leftIdentity(2, Self.add, on: 10))
    }

    @Test
    func `A program bound to done is that program`() async {
        #expect(await Operation.Laws.rightIdentity(Self.add(2), on: 10))
    }

    @Test
    func `Binding is associative`() async {
        #expect(await Operation.Laws.associativity(Self.add(1), Self.add, { Self.add($0 * 2) }, on: 10))
    }

    @Test
    func `A step bound to done is that step`() async {
        let step = Program<Int>.Calling<Fixture.Add>(input: 5) { result in
            switch result {
            case .success(let output): .done(output)
            }
        }
        #expect(await Operation.Laws.step(step, on: 1))
    }

    @Test
    func `A program runs its calls in order, each on the result before it`() async {
        let program = Self.add(1).flatMap { Self.add($0) }.map { $0 * 2 }
        let outcome = await Operation.Laws.outcome(of: program, on: 10)
        #expect(outcome.result == .success(42))
        #expect(outcome.calls == [Fixture.Step(value: 1), Fixture.Step(value: 11)])
    }

    @Test
    func `An operation's facts hold: its name, its return tag, its synchronous run, its injection`() async {
        #expect(Operation.Laws.named(Fixture.Add.self))
        #expect(Operation.Laws.returning(Fixture.Add.self))
        #expect(await Operation.Laws.synchronous(Fixture.Add.self, 3, 4))
        #expect(Operation.Laws.injection(Fixture.Add.self, 7))
    }
}
