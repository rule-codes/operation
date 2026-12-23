#if Syntax
    import Operation
    import Operation_Macro
    @testable import Operation_Macro_Plugin
    import Operation_Syntax
    import SwiftParser
    import SwiftSyntax
    import SwiftSyntaxMacroExpansion
    import Testing

    struct Stored {
        struct Member {
            var value: Int
        }

        @Operations
        protocol Interface {
            func run(action: @escaping () -> Void)
            func visit(_ body: @escaping @Sendable (Int) -> Void, depth: Int)
            func sum(_ values: Int...) -> Int
            func wait(for: Int)
            func shift(in x: Int, default: Int)
            func bounds() -> (default: Int, other: Int)
            func open(keyPath: Int)
            func save(newValue: Int)
            func wrap(x: Member)
            func `repeat`(id: Int)
            func `repeat`(name: String)
        }
    }

    @Suite
    struct `Operation.Analysis Tests` {
        private static func analysis(_ requirements: String) throws -> Operation.Analysis {
            let source = Parser.parse(source: "protocol Interface {\n\(requirements)\n}")
            let declaration = try #require(source.statements.first?.item.as(ProtocolDeclSyntax.self))
            return Operation.Analysis(
                declaration: declaration,
                owner: TypeSyntax(IdentifierTypeSyntax(name: .identifier("Search")))
            )
        }

        private static func reasons(_ requirements: String) throws -> [String] {
            let analysis = try Self.analysis(requirements)
            return analysis.diagnostics + Operation.Derivation.diagnostics(of: analysis)
        }

        @Test
        func `a name that opens an expression is forwarded in backticks`() throws {
            let analysis = try Self.analysis("func put(_ await: Int, _ consume: Int)")
            #expect(analysis.symbols.first?.construction == "`await`, `consume`")
        }

        @Test
        func `a keyword label needs no backticks where it is called`() throws {
            let analysis = try Self.analysis("func f(`for`: Int)")
            #expect(analysis.symbols.first?.construction == "for: `for`")
        }

        @Test
        func `a reserved name written in backticks is refused`() throws {
            #expect(try Self.reasons("func `Type`(_ x: Int)").contains { $0.contains("a name Swift reserves") })
        }

        @Test
        func `an implicitly unwrapped optional is stored as an optional`() throws {
            let symbol = try #require(try Self.analysis("func f(_ x: Int!) -> Int!").symbols.first)
            #expect(symbol.output.trimmedDescription == "Int?")
            #expect(symbol.inputs.first?.type.trimmedDescription == "Int?")
        }

        @Test
        func `an operation that throws Never is called without try`() throws {
            let symbol = try #require(try Self.analysis("func f() async throws(Never)").symbols.first)
            #expect(symbol.prefix == "await ")
        }

        @Test
        func `closures, variadics and keyword names are stored`() {
            var count = 0
            let run = Stored.Run.Input(action: {})
            run.action()
            let visit = Stored.Visit.Input({ _ in }, depth: 1)
            visit.body(visit.depth)
            count += Stored.Sum.Input([1, 2]).values.count
            count += Stored.Wait.Input(for: 1).`for`
            count += Stored.Shift.Input(in: 1, default: 2).`default`
            count += Stored.Open.Input(keyPath: 1).keyPath
            count += Stored.Save.Input(newValue: 1).newValue
            count += Stored.Wrap.Input(x: .init(value: 1)).value
            #expect(count == 8)
            #expect(Stored.Bounds.value(of: (default: 1, other: 2), at: .default) == 1)
            #expect(Stored.RepeatId.Input(id: 1).id == 1)
            #expect(Stored.RepeatName.Input(name: "a").name == "a")
        }

        @Test(
            arguments: [
                "func a()\n#if true\nfunc b()\n#endif",
                "func string(_ id: Int) -> String",
                "func text() -> [Text]",
                "func search(q: Int) -> Int",
                "func me() -> Self",
                "func copy(of x: Self)",
                "func holder() -> Owner",
                "func a(x: Value) -> (p: Int, q: Int)",
                "func a(x: Parameters)",
                "func a(on act: isolated Act)",
                "func a(_: Int)",
                "func type() -> Int",
                "func any()",
                "func visit(body: (Int) -> Void)",
                "func a(x: @autoclosure () -> Int)",
                "func each(_ body: @escaping () throws -> Void) rethrows",
                "func write(_ bytes: borrowing Swift::Span<UInt8>)",
            ]
        )
        func `an operation that cannot be derived is refused`(_ requirements: String) throws {
            #expect(try !Self.reasons(requirements).isEmpty)
        }

        @Test(
            arguments: [
                "func a(_ x: Search.Owner) -> Value",
                "func a(_ call: Operation.Application<B>)\nfunc b()",
                "func a(_ x: B.Input)\nfunc b()",
                "func a(x: Label)",
            ]
        )
        func `a name that no symbol captures is accepted`(_ requirements: String) throws {
            #expect(try Self.reasons(requirements) == [])
        }

        @Test
        func `an attribute is read from the value of its literal`() throws {
            let source = Parser.parse(
                source: #"@Operations(inputAttributes: "@available(*, deprecated, message: \"old\")") protocol Interface {}"#
            )
            let declaration = try #require(source.statements.first?.item.as(ProtocolDeclSyntax.self))
            let node = try #require(declaration.attributes.first?.as(AttributeSyntax.self))

            #expect(try Operation.Derivation.Input(node).attributes.count == 1)
        }

        @Test
        func `the symbols of a public extension are stated public`() throws {
            let extended = Parser.parse(source: "public extension Store {}")
            let context = Syntax(try #require(extended.statements.first?.item.as(ExtensionDeclSyntax.self)))
            let source = Parser.parse(source: "@Operations protocol Interface { func load(id: Int) }")
            let declaration = try #require(source.statements.first?.item.as(ProtocolDeclSyntax.self))
            let node = try #require(declaration.attributes.first?.as(AttributeSyntax.self))
            let peer = try #require(
                try Macro.expansion(of: node, providingPeersOf: declaration, in: BasicMacroExpansionContext(lexicalContext: [context]))
                    .first
            )

            #expect(peer.description.contains("public typealias Owner = Store"))
            #expect(peer.description.contains("public struct Input"))
            #expect(!peer.description.contains("public enum Load"))
        }

        @Test(arguments: ["Swift.Void", "Swift::Void", "(Void)", "()", "Void"])
        func `every spelling of Void is void`(_ spelling: String) throws {
            #expect(try Self.analysis("func a() -> \(spelling)").symbols[0].signature.isVoid)
        }

        @Test
        func `labels with underscores keep their mangled names apart`() throws {
            let symbols = try Self.analysis("func f(a_b: Int)\nfunc f(a: Int, b: Int)").symbols

            #expect(symbols[0].signature.mangled != symbols[1].signature.mangled)
        }
    }
#endif
