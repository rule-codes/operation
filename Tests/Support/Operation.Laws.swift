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
        let calls = Mutex(0)
        _ = Value.sending { value in
            calls.withLock { $0 += 1 }
            _ = consume value
        }
        return calls.withLock { $0 } == 0
    }
}
