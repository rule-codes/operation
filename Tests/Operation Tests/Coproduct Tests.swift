import Operation
import Testing

extension `Operation Tests` {
    @Suite
    struct `A coproduct throws its own failure` {
        struct Refusal: Swift::Error, Equatable {}

        struct Quiet: Operation.Coproduct {
            typealias Cases = Void
            typealias Owner = Void

            static var cases: Void { () }

            static func run(_ owner: Void, _ call: consuming Quiet) async {}
        }

        struct Loud: Operation.Coproduct {
            typealias Cases = Void
            typealias Owner = Void
            typealias Failure = Refusal

            static var cases: Void { () }

            static func run(_ owner: Void, _ call: consuming Loud) async throws(Refusal) {
                throw Refusal()
            }
        }
    }
}

extension `Operation Tests`.`A coproduct throws its own failure` {
    @Test(.timeLimit(.minutes(1)))
    func `A coproduct's failure is Never unless the conformance names another`() async {
        let _: Quiet.Failure.Type = Never.self
        let _: Loud.Failure.Type = Refusal.self
        await Quiet.run((), Quiet())
        do throws(Refusal) {
            try await Loud.run((), Loud())
            Issue.record("Expected the coproduct's failure")
        } catch {
            #expect(error == Refusal())
        }
    }
}
