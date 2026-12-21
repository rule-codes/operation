public import Operation
import Synchronization

extension Operation {

    @frozen
    public enum Laws {}
}

extension Operation.Laws {

    @inlinable
    public static func symbol<Index: Operation.Symbol>(_: Index.Type = Index.self, _ input: Index.Input) -> Bool
    where Index.Input: Copyable & Equatable {
        Operation.Application<Index>(input).input == input
    }

    @inlinable
    public static func operable<Index: Operation.Operable>(
        _: Index.Type = Index.self,
        _ owner: Index.Owner,
        _ input: Index.Input
    ) async -> Bool
    where Index.Input: Copyable & Equatable, Index.Output: Copyable & Equatable, Index.Failure: Equatable {
        let application: Result<Index.Output, Index.Failure>
        do throws(Index.Failure) {
            application = .success(try await Operation.Application<Index>(input).run(on: owner))
        } catch {
            application = .failure(error)
        }
        let direct: Result<Index.Output, Index.Failure>
        do throws(Index.Failure) {
            direct = .success(try await Index.run(owner, input))
        } catch {
            direct = .failure(error)
        }
        return application == direct
    }

    @inlinable
    public static func composed<Index: Operation.Composed>(
        _: Index.Type = Index.self,
        _ owner: Index.Owner,
        _ input: Index.Input
    ) async -> Bool
    where Index.Input: Copyable {
        let symbol: Bool
        do throws(Index.Failure) {
            _ = try await Index.run(owner, input)
            symbol = true
        } catch {
            symbol = false
        }
        let call: Bool
        do throws(Index.Call.Failure) {
            try await Index.Call.run(owner, Index.call(input))
            call = true
        } catch {
            call = false
        }
        return symbol == call
    }

    @inlinable
    public static func coproduct<Call: Operation.Coproduct & ~Copyable & ~Escapable>(
        _: Call.Type = Call.self
    ) -> Bool
    where Call.Cases: Equatable {
        Call.cases == Call.cases
    }

    @inlinable
    public static func labelled<Index: Operation.Labelled>(_: Index.Type = Index.self, _ output: Index.Output) -> Bool
    where Index.Value: Equatable {
        let labels = Array(Index.Label.allCases)
        return Set(labels).count == labels.count
            && labels.allSatisfy { Index.value(of: output, at: $0) == Index.value(of: output, at: $0) }
    }

    @inlinable
    public static func applying<Value: Operation.Applying>(_: Value.Type = Value.self, _ input: Value.Input) -> Bool
    where Value.Input: Equatable {
        Value(input).consume() == input
    }

    @inlinable
    public static func unary<Value: Operation.Unary & Equatable>(_: Value.Type = Value.self, _ field: Value.Field) -> Bool {
        Value(field) == Value(field)
    }

    @inlinable
    public static func parameterized<Value: Operation.Parameterized>(_: Value.Type = Value.self, _ parameters: Value.Parameters) -> Bool
    where Value.Parameters: Equatable {
        Value(parameters: parameters).parameters == parameters
    }

    public static func sending<Value: Operation.Sending & ~Copyable>(_: Value.Type = Value.self) -> Bool {
        let calls = Atomic<Int>(0)
        _ = Value.sending { value in
            calls.add(1, ordering: .sequentiallyConsistent)
            _ = consume value
        }
        return calls.load(ordering: .sequentiallyConsistent) == 0
    }

    @inlinable
    public static func named<Index: Operation.Named & ~Copyable & ~Escapable>(_: Index.Type = Index.self) -> Bool {
        Index.name == Index.name && !Index.name.isEmpty
    }

    @inlinable
    public static func returning<Index: Operation.Returning>(_: Index.Type = Index.self) -> Bool
    where Index.Output: Copyable & Escapable {
        (Index.Returned.self == Operation.Return.Nothing.self) == (Index.Output.self == Void.self)
    }

    @inlinable
    public static func synchronous<Index: Operation.Synchronous>(
        _: Index.Type = Index.self,
        _ owner: Index.Owner,
        _ input: Index.Input
    ) async -> Bool
    where Index.Input: Copyable, Index.Output: Copyable & Equatable, Index.Failure: Equatable {
        func direct() -> Result<Index.Output, Index.Failure> {
            do throws(Index.Failure) {
                return .success(try Index.run(owner, input))
            } catch {
                return .failure(error)
            }
        }
        let synchronous = direct()
        let asynchronous: Result<Index.Output, Index.Failure>
        do throws(Index.Failure) {
            asynchronous = .success(try await Index.run(owner, input))
        } catch {
            asynchronous = .failure(error)
        }
        return synchronous == asynchronous
    }

    @inlinable
    public static func injection<Index: Operation.Composed>(_: Index.Type = Index.self, _ input: Index.Input) -> Bool
    where Index.Input: Copyable & Equatable {
        Index.input(from: Index.call(input)) == input
    }

    @inlinable
    public static func outcome<Call: Operation.Coproduct, Output, Failure: Swift.Error>(
        of program: Operation.Program<Call, Output, Failure>,
        on owner: Call.Owner
    ) async -> (result: Result<Output, Failure>, calls: [Call]) {
        var calls: [Call] = []
        do throws(Failure) {
            let output = try await program.run(on: owner) { calls.append($0) }
            return (.success(output), calls)
        } catch {
            return (.failure(error), calls)
        }
    }

    @inlinable
    public static func equal<Call: Operation.Coproduct & Equatable, Output: Equatable, Failure: Swift.Error & Equatable>(
        _ first: Operation.Program<Call, Output, Failure>,
        _ second: Operation.Program<Call, Output, Failure>,
        on owner: Call.Owner
    ) async -> Bool {
        let first = await outcome(of: first, on: owner)
        let second = await outcome(of: second, on: owner)
        return first.result == second.result && first.calls == second.calls
    }

    @inlinable
    public static func unit<Index: Operation.Composed>(
        _: Index.Type = Index.self,
        _ owner: Index.Owner,
        _ input: Index.Input
    ) async -> Bool
    where
        Index.Input: Copyable,
        Index.Output: Copyable & Equatable,
        Index.Failure: Equatable,
        Index.Call: Copyable & Equatable
    {
        let program = Operation.Program<Index.Call, Index.Output, Index.Failure>.call(Index.self, input)
        let ran = await outcome(of: program, on: owner)
        let direct: Result<Index.Output, Index.Failure>
        do throws(Index.Failure) {
            direct = .success(try await Index.run(owner, input))
        } catch {
            direct = .failure(error)
        }
        return ran.result == direct && ran.calls == [Index.call(input)]
    }

    @inlinable
    public static func identity<
        Call: Operation.Coproduct & Equatable,
        Value,
        Output: Equatable,
        Failure: Swift.Error & Equatable
    >(
        left value: Value,
        _ transform: @escaping (Value) -> Operation.Program<Call, Output, Failure>,
        on owner: Call.Owner
    ) async -> Bool {
        await equal(Operation.Program<Call, Value, Failure>.done(value).flatMap(transform), transform(value), on: owner)
    }

    @inlinable
    public static func identity<Call: Operation.Coproduct & Equatable, Output: Equatable, Failure: Swift.Error & Equatable>(
        right program: Operation.Program<Call, Output, Failure>,
        on owner: Call.Owner
    ) async -> Bool {
        await equal(program.flatMap { .done($0) }, program, on: owner)
    }

    @inlinable
    public static func associativity<
        Call: Operation.Coproduct & Equatable,
        First,
        Second,
        Output: Equatable,
        Failure: Swift.Error & Equatable
    >(
        _ program: Operation.Program<Call, First, Failure>,
        _ first: @escaping (First) -> Operation.Program<Call, Second, Failure>,
        then second: @escaping (Second) -> Operation.Program<Call, Output, Failure>,
        on owner: Call.Owner
    ) async -> Bool {
        await equal(
            program.flatMap(first).flatMap(second),
            program.flatMap { first($0).flatMap(second) },
            on: owner
        )
    }

    @inlinable
    public static func step<Step: Operation.Step>(_ step: Step, on owner: Step.Call.Owner) async -> Bool
    where Step.Call: Equatable, Step.Output: Equatable, Step.Failure: Equatable {
        let pending = Operation.Program<Step.Call, Step.Output, Step.Failure>.Pending(call: step.call) { owner in
            await step.run(on: owner)
        }
        return await equal(.step(pending.then { .done($0) }), .step(pending), on: owner)
    }
}
