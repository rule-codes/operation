#if Syntax
    import Operation
    import Operation_Macro
    import Operation_Syntax
    @testable import Operation_Macro_Plugin
    import SwiftParser
    import SwiftSyntax
    import SwiftSyntaxMacroExpansion
    import SwiftSyntaxMacros
    import Testing

    struct Outcome {
        struct Refusal: Swift::Error {}
        struct Box {}

        @Operations
        protocol Interface {
            func reset()
            func load() throws(Refusal) -> Int
            func send(_ box: sending Box)
        }
    }

    struct Renaming {
        struct Name {
            var value: String
        }

        @Operations
        protocol Interface {
            func rename(to name: Name)
            func configure(parameters: Int)
        }
    }

    struct Tagged {
        @Operations(inputConformances: ["Hashable"])
        protocol Interface {
            func tag(_ value: Int, _ weight: Int)
            func mark(_ value: Int)
        }
    }

    private struct Hidden {
        @Operations
        private protocol Interface {
            func ping()
        }
    }

    private func isOperable<Symbol: Operation::Operation.Symbol>(_: Symbol.Type) -> Bool { false }
    private func isOperable<Symbol: Operation::Operation.Operable>(_: Symbol.Type) -> Bool { true }
    private func isCoproduct<Value>(_: Value.Type) -> Bool { false }
    private func isCoproduct<Value: Operation::Operation.Coproduct>(_: Value.Type) -> Bool { true }
    private func isUnary<Value>(_: Value.Type) -> Bool { false }
    private func isUnary<Value: Operation::Operation.Unary>(_: Value.Type) -> Bool { true }
    private func isParameterized<Value>(_: Value.Type) -> Bool { false }
    private func isParameterized<Value: Operation::Operation.Parameterized>(_: Value.Type) -> Bool { true }
    private func requireHashable<Value: Hashable>(_: Value) {}
    private func requireNoncopyable<Value: ~Copyable>(_: consuming Value) {}

    @Suite
    struct `Derivation Tests` {
        private static func analysis(_ requirements: String, access: String = "") throws -> Operation.Analysis {
            let source = Parser.parse(source: "\(access)protocol Interface {\n\(requirements)\n}")
            let declaration = try #require(source.statements.first?.item.as(ProtocolDeclSyntax.self))
            return Operation.Analysis(
                declaration: declaration,
                owner: TypeSyntax(IdentifierTypeSyntax(name: .identifier("Domain")))
            )
        }

        private static func attribute(_ text: String) throws -> AttributeSyntax {
            let source = Parser.parse(source: "\(text)\nprotocol Interface {}")
            let declaration = try #require(source.statements.first?.item.as(ProtocolDeclSyntax.self))
            return try #require(declaration.attributes.first?.as(AttributeSyntax.self))
        }

        private static func expand(_ source: String, in context: [Syntax]) throws -> String? {
            let parsed = Parser.parse(source: source)
            let declaration = try #require(parsed.statements.first?.item.as(ProtocolDeclSyntax.self))
            let node = try #require(declaration.attributes.first?.as(AttributeSyntax.self))
            do throws(MacroExpansionErrorMessage) {
                _ = try Macro.expansion(
                    of: node,
                    providingPeersOf: declaration,
                    in: BasicMacroExpansionContext(lexicalContext: context)
                )
                return nil
            } catch {
                return error.message
            }
        }

        @Test
        func `the macro derives only the symbol, never an operable or a coproduct`() {
            #expect(!isOperable(Greeting.Greet.self))
            #expect(!isCoproduct(Greeting.Greet.self))
            #expect(!isOperable(Outcome.Load.self))
        }

        @Test
        func `each function is one symbol, a peer owned by the enclosing type`() throws {
            let _: Greeting.Greet.Owner.Type = Greeting.self
            let _: Outcome.Reset.Owner.Type = Outcome.self
            let _: Hidden.Ping.Owner.Type = Hidden.self
            let analysis = try Self.analysis("func a()\nfunc b(_ x: Int)")

            #expect(Operation.Derivation.peers(of: analysis).count == 2)
        }

        @Test
        func `the symbol has the protocol's access level, with private widened to fileprivate`() throws {
            let levels = try ["public ", "package ", "fileprivate ", "private ", ""].map { access in
                Operation.Derivation.access(of: try Self.analysis("func a()", access: access).declaration)
            }

            #expect(levels == ["public ", "package ", "fileprivate ", "fileprivate ", ""])
        }

        @Test
        func `an overload takes its first label, or its local name for _, and one without parameters keeps the name`() throws {
            let analysis = try Self.analysis("func fetch()\nfunc fetch(_ id: Int)\nfunc fetch(by name: String)\nfunc single(_ value: Int)")

            #expect(analysis.symbols.map(\.name) == ["Fetch", "FetchId", "FetchBy", "Single"])
        }

        @Test
        func `overloads with one first label take as many labels as tell them apart`() throws {
            let analysis = try Self.analysis(
                "func replace(org: Int)\nfunc replace(org: Int, repository: Int)\nfunc replace(team: Int, member: Int)"
            )

            #expect(analysis.symbols.map(\.name) == ["ReplaceOrg", "ReplaceOrgRepository", "ReplaceTeam"])
        }

        @Test
        func `an operation named by a keyword gives a type without backticks and a case with them`() throws {
            let analysis = try Self.analysis("func `return`(id: Int)\nfunc `repeat`()\nfunc `repeat`(times: Int)")

            #expect(analysis.symbols.map(\.name) == ["Return", "Repeat", "RepeatTimes"])
            #expect(analysis.symbols.map(\.case) == ["`return`", "`repeat`", "repeatTimes"])
        }

        @Test
        func `an operation named by words with spaces keeps its name as written`() throws {
            let analysis = try Self.analysis("func `has legal personality`(id: Int)")

            #expect(analysis.symbols.map(\.name) == ["`has legal personality`"])
            #expect(analysis.symbols.map(\.case) == ["`has legal personality`"])
        }

        @Test
        func `the output is the return type or Void, and the failure is the thrown type`() {
            let _: Outcome.Reset.Output.Type = Void.self
            let _: Outcome.Reset.Failure.Type = Never.self
            let _: Outcome.Load.Output.Type = Int.self
            let _: Outcome.Load.Failure.Type = Outcome.Refusal.self
        }

        @Test
        func `a sent parameter makes the input noncopyable`() {
            requireNoncopyable(Outcome.Send.Input(Outcome.Box()))
        }

        @Test
        func `a single parameter makes the input unary, read and written through to its field`() {
            var input = Renaming.Rename.Input(Renaming.Name(value: "a"))
            #expect(isUnary(Renaming.Rename.Input.self))
            #expect(Renaming.Rename.Input(to: Renaming.Name(value: "a")).name.value == "a")
            #expect(input.fieldValue.value == "a")
            input.value = "b"
            #expect(input.value == "b")
            #expect(input.name.value == "b")
        }

        @Test
        func `an input with a parameter named parameters is not parameterized`() {
            #expect(!isParameterized(Renaming.Configure.Input.self))
            #expect(isParameterized(Renaming.Rename.Input.self))
        }

        @Test
        func `a parameter type that names a derived symbol is resolved against the owner`() throws {
            let analysis = try Self.analysis(
                "func greet(_ a: Greet, _ b: Input, _ c: Output, _ d: Failure, _ e: Application, _ f: Run) -> Greet"
            )

            #expect(
                analysis.symbols[0].inputs.map(\.type.trimmedDescription) == [
                    "Domain.Greet", "Domain.Input", "Domain.Output", "Domain.Failure", "Domain.Application", "Domain.Run",
                ]
            )
            #expect(analysis.symbols[0].output.trimmedDescription == "Domain.Greet")
        }

        @Test
        func `input conformances and attributes go on every input`() throws {
            requireHashable(Tagged.Tag.Input(1, 2))
            requireHashable(Tagged.Mark.Input(1))
            let input = try Operation.Derivation.Input(
                Self.attribute(#"@Operations(inputConformances: ["Hashable"], inputAttributes: "@Finite")"#)
            )
            let peers = Operation.Derivation.peers(
                of: try Self.analysis("func a(_ x: Int, _ y: Int)\nfunc b(_ x: Int)"),
                input: input
            )

            #expect(input.conformances == ["Hashable"])
            #expect(input.attributes.map(\.trimmedDescription) == ["@Finite"])
            #expect(peers.count == 2)
            #expect(peers.allSatisfy { $0.description.contains("@Finite\n") })
            #expect(peers.allSatisfy { $0.description.contains("Hashable {") })
        }

        @Test
        func `input conformances and attributes accept only literal names`() throws {
            #expect(throws: (any Swift::Error).self) {
                try Operation.Derivation.Input(Self.attribute("@Operations(inputConformances: names)"))
            }
            #expect(throws: (any Swift::Error).self) {
                try Operation.Derivation.Input(Self.attribute(#"@Operations(inputConformances: ["\(name)"])"#))
            }
            #expect(throws: (any Swift::Error).self) {
                try Operation.Derivation.Input(Self.attribute(#"@Operations(inputAttributes: "\(attribute)")"#))
            }
        }

        @Test
        func `two operations that would be one symbol give no symbols and name the reason`() throws {
            let peers = Operation.Derivation.peers(of: try Self.analysis("func completed(in bucket: String)\nfunc completed(in other: Int)"))

            #expect(peers.count == 1)
            #expect(peers[0].trimmedDescription.hasPrefix("#error("))
            #expect(peers[0].trimmedDescription.contains("`completed(in:)`"))
        }

        @Test
        func `the macro gives no symbols for a refused operation and names it`() throws {
            let owner = Syntax(try #require(Parser.parse(source: "struct Domain {}").statements.first?.item.as(StructDeclSyntax.self)))
            let message = try Self.expand("@Operations\nprotocol Interface {\nfunc mutate(_ value: inout Int)\n}", in: [owner])

            #expect(message?.contains("`mutate(value:)` has an inout parameter") == true)
            #expect(try Self.expand("@Operations\nprotocol Interface {\nfunc read(_ value: Int)\n}", in: [owner]) == nil)
        }

        @Test
        func `the macro rejects a protocol that is not nested in an enum, struct or extension`() throws {
            let holder = Syntax(try #require(Parser.parse(source: "class Domain {}").statements.first?.item.as(ClassDeclSyntax.self)))

            #expect(try Self.expand("@Operations\nprotocol Interface {\nfunc read(_ value: Int)\n}", in: []) != nil)
            #expect(try Self.expand("@Operations\nprotocol Interface {\nfunc read(_ value: Int)\n}", in: [holder]) != nil)
        }

        @Test
        func `a caller of peers adds conformances and members chosen per symbol`() throws {
            let peers = Operation.Derivation.peers(
                of: try Self.analysis("func a()\nfunc b()"),
                conformances: { $0.name == "A" ? ["Sendable"] : [] },
                members: { Parser.parse(source: "static let tag = \"\($0.name)\"").statements.compactMap { $0.item.as(DeclSyntax.self) } }
            )

            #expect(peers[0].description.contains("Operation::Operation.Symbol, Sendable {"))
            #expect(!peers[1].description.contains("Sendable"))
            #expect(peers[0].description.contains(#"static let tag = "A""#))
            #expect(peers[1].description.contains(#"static let tag = "B""#))
        }

        private static func signature(_ function: String) throws -> Operation.Signature {
            let source = Parser.parse(source: "protocol Interface {\n\(function)\n}")
            let declaration = try #require(source.statements.first?.item.as(ProtocolDeclSyntax.self))
            return Operation.Signature(try #require(declaration.memberBlock.members.first?.decl.as(FunctionDeclSyntax.self)))
        }

        @Test
        func `a symbol states the effects of its function and the words that call it`() throws {
            let analysis = try Self.analysis("func load(_ id: Int) async throws(Refusal) -> Int\nfunc save() throws\nfunc ping()")
            let load = analysis.symbols[0]

            #expect(load.effects == " async throws(Refusal)")
            #expect(load.prefix == "try await ")
            #expect(analysis.symbols[1].failure.trimmedDescription == "any Swift.Error")
            #expect(analysis.symbols[2].effects.isEmpty)
            #expect(analysis.symbols[2].prefix.isEmpty)
            #expect(analysis.symbols[2].failure.trimmedDescription == "Never")
            #expect(String(describing: load.algebra).contains("async"))
        }

        @Test
        func `a signature gives its selector, its algebra and the call that forwards to its stored closure`() throws {
            let load = try Self.signature("func load(_ id: inout Int) async throws -> Int")
            let ignore = try Self.signature("func ignore(_: Int)")

            #expect(load.invocation.trimmedDescription == "try await (self._load_id)(&id)")
            #expect(String(describing: load.algebra).contains("load(id:)"))
            #expect(ignore.selector == "ignore(_:)")
            #expect(ignore.invocation.trimmedDescription.hasPrefix("(self._ignore__)"))
        }

        @Test
        func `a tuple of labelled values of one type gives its symbol a label for each`() throws {
            let peers = Operation.Derivation.peers(of: try Self.analysis("func split(_ x: Int) -> (low: Int, high: Int)"))
            let symbol = try #require(peers.first).description

            #expect(symbol.contains("case low, high"))
            #expect(symbol.contains("case .high: output.high"))
        }

        @Test
        func `an input conformance may be named through its module`() throws {
            let input = try Operation.Derivation.Input(Self.attribute(#"@Operations(inputConformances: ["Swift.Hashable"])"#))

            #expect(input.conformances == ["Swift.Hashable"])
        }

        @Test
        func `a stored function type drops trivia and spells an unwrapped optional as optional`() throws {
            let source = Parser.parse(source: "protocol P { func f(\n_ x: Int! // the input\n) -> Int! }")
            let declaration = try #require(source.statements.first?.item.as(ProtocolDeclSyntax.self))
            let function = try #require(declaration.memberBlock.members.first?.decl.as(FunctionDeclSyntax.self))

            #expect(Operation.Signature(function).closure.trimmedDescription == "(Int?) -> Int?")
        }
    }
#endif
