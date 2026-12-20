import Operation_Test_Support
import Testing

extension `Operation Tests` {
    @Suite
    struct `Operation laws hold for their conformers` {
        enum Echo: Operation.Operable {
            typealias Input = Int
            typealias Output = Int
            typealias Failure = Never
            typealias Owner = Int

            static func run(_ owner: Int, _ input: consuming Int) async -> Int {
                input + owner
            }
        }

        struct Step: Operation.Coproduct, Equatable {
            typealias Cases = [String]
            typealias Owner = Int

            let value: Int

            static var cases: [String] { ["step"] }

            static func run(_ owner: Int, _ call: consuming Step) async {}
        }

        enum Add: Operation.Composed, Operation.Synchronous, Operation.Named, Operation.Returning {
            typealias Input = Int
            typealias Output = Int
            typealias Failure = Never
            typealias Owner = Int
            typealias Call = Step

            typealias Returned = Operation.Return.Value<Int>

            static var name: String { "add" }

            static func run(_ owner: Int, _ input: consuming Int) -> Int {
                input + owner
            }

            static func call(_ input: consuming Int) -> Step { Step(value: input) }

            static func input(from call: consuming Step) -> Int? { call.value }
        }

        enum Side: CaseIterable, Hashable {
            case head
            case tail
        }

        enum Pick: Operation.Labelled {
            typealias Input = Int
            typealias Output = [Int]
            typealias Failure = Never
            typealias Value = Int
            typealias Label = Side

            static func value(of output: [Int], at label: Side) -> Int {
                switch label {
                case .head: output[0]
                case .tail: output.last ?? output[0]
                }
            }
        }

        struct Field: Operation.Unary, Equatable {
            let field: Int

            init(_ field: Int) { self.field = field }
        }

        struct Settings: Operation.Parameterized {
            let parameters: Int
        }

        struct Message: Operation.Sending, ~Copyable {
            typealias Sending = Void

            static func sending(_ send: @escaping (consuming Message) -> Void) {}
        }
    }
}

extension `Operation Tests`.`Operation laws hold for their conformers` {
    @Test
    func `A symbol keeps its input in an application`() {
        #expect(Operation.Laws.symbol(Echo.self, 42))
    }

    @Test(.timeLimit(.minutes(1)))
    func `An operable runs the same by application and by symbol`() async {
        #expect(await Operation.Laws.operable(Echo.self, 3, 42))
    }

    @Test(.timeLimit(.minutes(1)))
    func `A composed symbol succeeds with its call`() async {
        #expect(await Operation.Laws.composed(Add.self, 3, 42))
    }

    @Test
    func `A coproduct has constant cases`() {
        #expect(Operation.Laws.coproduct(Step.self))
    }

    @Test
    func `A labelled symbol has distinct labels and a stable value`() {
        #expect(Operation.Laws.labelled(Pick.self, [1, 2, 3]))
    }

    @Test
    func `An applying value gives its input back`() {
        #expect(Operation.Laws.applying(Operation.Application<Echo>.self, 42))
    }

    @Test
    func `A unary value is made from its field`() {
        #expect(Operation.Laws.unary(Field.self, 42))
    }

    @Test
    func `A parameterized value keeps its parameters`() {
        #expect(Operation.Laws.parameterized(Settings.self, 42))
    }

    @Test
    func `A sender does not send when it is made`() {
        #expect(Operation.Laws.sending(Message.self))
    }
}
