#if Syntax
    import Operation
    import Operation_Macro
    import Operation_Syntax
    import SwiftParser
    import SwiftSyntax
    import Testing

    struct Greeting {
        struct Name: Hashable {
            var value: String
        }

        struct Input: Hashable {}

        struct Refusal: Swift::Error {}

        @Operations
        protocol Interface {
            func greet(_ name: Name) async -> String
            func echo(_ values: [Input]) throws(Refusal) -> Int
            func callAsFunction() -> Int
            func callAsFunction(_ id: Int) throws(Refusal) -> Int
            func completed(in bucket: String) -> Int
            func completed(matching prefix: String, limit: Int?) -> Int
        }
    }

    struct Linear {
        struct Token: ~Copyable {
            let value: Int
        }

        @Operations
        protocol Interface {
            func consume(_ token: consuming Token) -> Int
        }
    }

    struct Lent {
        @Operations
        protocol Interface {
            func measure(_ text: borrowing String) -> Int
        }
    }

    private func requireHashable<Value: Hashable>(_: Value) {}
    private func requireNoncopyable<Value: ~Copyable>(_: consuming Value) {}

    @Suite
    struct `Operations Tests` {
        @Test
        func `every function is a symbol whose Input is its parameters`() {
            let _: Greeting.Greet.Input.Type = Greeting.Greet.Input.self
            let _: Greeting.Greet.Output.Type = String.self
            let _: Greeting.Greet.Failure.Type = Never.self
            let _: Greeting.Echo.Failure.Type = Greeting.Refusal.self
            let _: Greeting.Run.Output.Type = Int.self
            let _: Greeting.Id.Input.Type = Greeting.Id.Input.self
            let _: Greeting.CompletedIn.Input.Type = Greeting.CompletedIn.Input.self
            let _: Greeting.CompletedMatching.Input.Type = Greeting.CompletedMatching.Input.self
            var input = Greeting.Greet.Input(Greeting.Name(value: "Blob"))
            input.name.value = "Other"
            requireHashable(input)
            #expect(input.name == Greeting.Name(value: "Other"))
            #expect(Greeting.Echo.Input([.init()]).values == [Greeting.Input()])
            #expect(Greeting.CompletedMatching.Input(matching: "ab", limit: nil).prefix == "ab")
            #expect(Greeting.Greet.Application(.init(.init(value: "a"))).input.name.value == "a")
        }

        @Test
        func `a borrowed parameter of a copyable type is stored as its input's value`() {
            #expect(Lent.Measure.Input("abc").text == "abc")
        }

        @Test
        func `a transferred parameter makes the input noncopyable`() {
            requireNoncopyable(Linear.Consume.Input(Linear.Token(value: 1)))
        }

        @Test
        func `analysis names symbols, variants and cases`() throws {
            let source = Parser.parse(
                source: """
                    protocol Interface {
                        func greet(_ name: Name) async -> String
                        func callAsFunction() -> Int
                        func callAsFunction(_ id: Int) throws -> Int
                        func completed(in bucket: String) -> Int
                        func completed(matching prefix: String, limit: Int?) -> Int
                    }
                    """
            )
            let declaration = try #require(source.statements.first?.item.as(ProtocolDeclSyntax.self))
            let analysis = Operation.Analysis(
                declaration: declaration,
                owner: TypeSyntax(IdentifierTypeSyntax(name: .identifier("Domain")))
            )

            #expect(analysis.diagnostics.isEmpty)
            #expect(analysis.symbols.map(\.name) == ["Greet", "Run", "Id", "CompletedIn", "CompletedMatching"])
            #expect(analysis.symbols.map(\.case) == ["greet", "run", "id", "completedIn", "completedMatching"])
            #expect(analysis.symbols.map(\.isPrimary) == [false, true, true, false, false])
            #expect(analysis.symbols[0].input(owner: "Domain") == "Domain.Greet.Input")
            #expect(analysis.symbols[0].parameter(owner: "Domain") == "Domain.Greet.Input")
            #expect(analysis.symbols[0].inputs.map(\.type.trimmedDescription) == ["Name"])
            #expect(analysis.symbols[4].construction == "matching: prefix, limit: limit")
            #expect(analysis.symbols[2].failure.trimmedDescription == "any Swift.Error")
        }
    }

    @Suite
    struct `Ownership Tests` {
        private static func analysis(_ requirements: String) throws -> Operation.Analysis {
            let source = Parser.parse(source: "protocol Interface {\n\(requirements)\n}")
            let declaration = try #require(source.statements.first?.item.as(ProtocolDeclSyntax.self))
            return Operation.Analysis(
                declaration: declaration,
                owner: TypeSyntax(IdentifierTypeSyntax(name: .identifier("Domain")))
            )
        }

        @Test
        func `an inout parameter is read, and its symbol says the input cannot be owned`() throws {
            let analysis = try Self.analysis("func mutate(_ value: inout Int)\nfunc read(_ value: Int) -> Int")

            #expect(analysis.diagnostics.isEmpty)
            #expect(analysis.symbols[0].signature.parameters[0].isInout)
            #expect(analysis.symbols[0].refusals.count == 1)
            #expect(analysis.symbols[0].refusals[0].contains("`mutate(value:)` has an inout parameter"))
            #expect(analysis.symbols[1].refusals.isEmpty)
        }

        @Test
        func `a standard library span is refused when it is written with its module`() throws {
            let analysis = try Self.analysis("func sum(_ bytes: borrowing Swift.Span<UInt8>) -> Int\nfunc raw(_ bytes: Swift.RawSpan)")

            #expect(analysis.diagnostics.isEmpty)
            #expect(analysis.symbols[0].refusals == ["`sum(bytes:)` takes a `Swift.Span<UInt8>`, which is nonescapable; an operation's input is an owned value"])
            #expect(analysis.symbols[1].refusals.count == 1)
        }

        @Test
        func `a type named Span that is not written as the standard library's is not refused`() throws {
            let analysis = try Self.analysis("func a(_ span: Span<UInt8>)\nfunc b(_ span: Trace.Span)\nfunc c(_ span: borrowing Text.Line.Span)")

            #expect(analysis.symbols.map(\.refusals) == [[], [], []])
        }

        @Test
        func `a borrowed, consumed or sent parameter is not refused by syntax`() throws {
            let analysis = try Self.analysis("func take(_ a: borrowing String, _ b: consuming Token, _ c: sending Box)")

            #expect(analysis.symbols[0].refusals.isEmpty)
            #expect(Operation.Derivation.diagnostics(of: analysis).isEmpty)
        }

        @Test
        func `a borrowed parameter's symbol refuses a noncopyable type and says to consume it`() throws {
            let peers = Operation.Derivation.peers(of: try Self.analysis("func take(token: borrowing Token)"))
            let symbol = try #require(peers.first).trimmedDescription

            #expect(symbol.contains("@available(*, unavailable, message: \"`take(token:)` borrows `token`, which is noncopyable"))
            #expect(symbol.contains("write `consuming` instead of `borrowing`"))
            #expect(symbol.contains("_borrowed0((Token).self)"))
        }

        @Test
        func `a consumed parameter needs no copyability check`() throws {
            let peers = Operation.Derivation.peers(of: try Self.analysis("func take(token: consuming Token)"))

            #expect(try #require(peers.first).trimmedDescription.contains("_borrowed") == false)
        }

        @Test
        func `the derivation gives no symbols for an input that cannot be owned`() throws {
            let analysis = try Self.analysis("func mutate(_ value: inout Int)")
            let peers = Operation.Derivation.peers(of: analysis)

            #expect(Operation.Derivation.diagnostics(of: analysis) == analysis.symbols[0].refusals)
            #expect(peers.count == 1)
            #expect(peers[0].trimmedDescription.hasPrefix("#error("))
            #expect(peers[0].trimmedDescription.contains("`mutate(value:)` has an inout parameter"))
        }

        @Test
        func `two operations that would be one symbol are refused by the derivation, not the analysis`() throws {
            let analysis = try Self.analysis("func completed(in bucket: String)\nfunc completed(in other: Int)")

            #expect(analysis.diagnostics.isEmpty)
            #expect(Operation.Derivation.diagnostics(of: analysis).count == 1)
        }

        @Test
        func `a generic operation is refused by the analysis`() throws {
            let analysis = try Self.analysis("func map<T>(_ value: T) -> T")

            #expect(
                analysis.diagnostics == [
                    "`map(value:)` is generic; an operation's input is one value. Declare the operation over one type and write the generic function in an extension that calls it"
                ]
            )
        }

        @Test
        func `an opaque parameter is refused by the analysis, and an existential one is not`() throws {
            let opaque = try Self.analysis("func get(_ flags: [some Flag]) -> Int")

            #expect(
                opaque.diagnostics == [
                    "`get(flags:)` takes a `[some Flag]`, which makes it generic; an operation's input is one value. Declare the operation over one type and write the generic function in an extension that calls it"
                ]
            )
            #expect(try Self.analysis("func get(_ flag: any Flag) -> Int").diagnostics.isEmpty)
        }

        @Test
        func `a borrowed copyable parameter is copied into the input`() {
            #expect(Lent.Measure.Input("abc").text == "abc")
        }
    }

    extension Lent.Measure.Input: Sendable {}
    extension Greeting.Greet.Input: Hashable, Sendable {}
    extension Greeting.Echo.Input: Hashable, Sendable {}
    extension Greeting.Run.Input: Hashable, Sendable {}
    extension Greeting.Id.Input: Hashable, Sendable {}
    extension Greeting.CompletedIn.Input: Hashable, Sendable {}
    extension Greeting.CompletedMatching.Input: Hashable, Sendable {}
    extension Linear.Consume.Input: Sendable {}

    struct Twin {
        @Operations
        protocol Interface {
            func split(_ value: Int) -> (`left half`: Int, `right half`: Int)
            func mixed(_ value: Int) -> (count: Int, name: String)
            func single(_ value: Int) -> Int
        }
    }

    private func isLabelled<Symbol: Operation::Operation.Symbol>(_: Symbol.Type) -> Bool { false }
    private func isLabelled<Symbol: Operation::Operation.Labelled>(_: Symbol.Type) -> Bool { true }

    @Test func `labelled outputs are read by label`() {
        #expect(Twin.Split.Label.allCases == [.`left half`, .`right half`])
        #expect(Twin.Split.value(of: (`left half`: 1, `right half`: 2), at: .`right half`) == 2)
        #expect(isLabelled(Twin.Split.self))
        #expect(!isLabelled(Twin.Mixed.self))
        #expect(!isLabelled(Twin.Single.self))
    }

    private func parameters<Input: Operation::Operation.Parameterized>(of input: Input) -> Input.Parameters { input.parameters }

    @Test func `an input gives its parameters by position and is built from them`() {
        let matching = Greeting.CompletedMatching.Input(matching: "a", limit: 3)
        let pairs: ((Void, String), Int?) = parameters(of: matching)
        #expect(pairs.0.1 == "a")
        #expect(pairs.1 == 3)
        #expect(Greeting.CompletedMatching.Input(parameters: (((), "b"), nil)) == .init(matching: "b", limit: nil))
        #expect(Greeting.Id.Input(parameters: ((), 4)).id == 4)
        let none: Void = parameters(of: Greeting.Run.Input())
        #expect(Greeting.Run.Input(parameters: none) == Greeting.Run.Input())
        #expect(Lent.Measure.Input(parameters: ((), "abc")).text == "abc")
    }
#endif
