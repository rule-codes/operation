#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Operation
    import Operation_Syntax
    import SwiftParser
    import SwiftSyntax
    import Testing

    extension Allocations {
        private static let source = Parser.parse(
            source: """
                @Operations(inputConformances: ["Hashable"])
                public protocol Interface {
                    func fetch(id: Int) throws(Failure) -> Int
                    func store(_ value: inout Int)
                }
                """
        )
        private static let declaration = Self.source.statements.first!.item.as(ProtocolDeclSyntax.self)!
        private static let attribute = Self.declaration.attributes.first!.as(AttributeSyntax.self)!
        private static let function = Self.declaration.memberBlock.members.first!.decl.as(FunctionDeclSyntax.self)!
        private static let owner = TypeSyntax(IdentifierTypeSyntax(name: .identifier("Domain")))
        // SAFETY: built once and only read.
        nonisolated(unsafe) private static let analysis = Operation.Analysis(declaration: Self.declaration, owner: Self.owner)
        // SAFETY: built once and only read.
        nonisolated(unsafe) private static let symbol = Self.analysis.symbols[0]
        // SAFETY: built once and only read.
        nonisolated(unsafe) private static let signature = Operation.Signature(Self.function)
        // SAFETY: built once and only read.
        nonisolated(unsafe) private static let parameter = Self.signature.parameters[0]

        @Test
        func `Analysis init by hand`() {
            Self.record("Operation.Analysis.init(declaration:owner:shadowed:)", expected: 443) {
                Benchmark.consume(Operation.Analysis(declaration: Self.declaration, owner: Self.owner).symbols.count)
            }
        }

        @Test
        func `Analysis algebra by hand`() {
            Self.record("Operation.Analysis.algebra", expected: 167) {
                do {
                    Benchmark.consume(try Self.analysis.algebra)
                } catch {
                    Benchmark.consume(0)
                }
            }
        }

        @Test
        func `Signature init by hand`() {
            Self.record("Operation.Signature.init(_:)", expected: 141) {
                Benchmark.consume(Operation.Signature(Self.function).selector)
            }
        }

        @Test
        func `Derivation input init by hand`() {
            Self.record("Operation.Derivation.Input.init(_:)", expected: 45) {
                do {
                    Benchmark.consume(try Operation.Derivation.Input(Self.attribute).conformances)
                } catch {
                    Benchmark.consume(0)
                }
            }
        }

        @Test
        func `Derivation peers by hand`() {
            Self.record(
                "Operation.Derivation.peers(of:inputAttributes:inputConformances:conformances:members:)",
                expected: 26
            ) {
                Benchmark.consume(Operation.Derivation.peers(of: Self.analysis).count)
            }
        }

        @Test
        func `Derivation diagnostics by hand`() {
            Self.record("Operation.Derivation.diagnostics(of:)", expected: 3) {
                Benchmark.consume(Operation.Derivation.diagnostics(of: Self.analysis))
            }
        }

        @Test
        func `Derivation access by hand`() {
            Self.record("Operation.Derivation.access(of:)", expected: 0) {
                Benchmark.consume(Operation.Derivation.access(of: Self.declaration))
            }
        }

        @Test
        func `Symbol case by hand`() {
            Self.record("Operation.Analysis.Symbol.`case`", expected: 0) { Benchmark.consume(Self.symbol.case) }
        }

        @Test
        func `Symbol algebra by hand`() {
            Self.record("Operation.Analysis.Symbol.algebra", expected: 118) { Benchmark.consume(Self.symbol.algebra) }
        }

        @Test
        func `Symbol construction by hand`() {
            Self.record("Operation.Analysis.Symbol.construction", expected: 29) {
                Benchmark.consume(Self.symbol.construction)
            }
        }

        @Test
        func `Symbol effects by hand`() {
            Self.record("Operation.Analysis.Symbol.effects", expected: 45) { Benchmark.consume(Self.symbol.effects) }
        }

        @Test
        func `Symbol input by hand`() {
            Self.record("Operation.Analysis.Symbol.input(owner:)", expected: 1) {
                Benchmark.consume(Self.symbol.input(owner: "Domain"))
            }
        }

        @Test
        func `Symbol parameter by hand`() {
            Self.record("Operation.Analysis.Symbol.parameter(owner:)", expected: 1) {
                Benchmark.consume(Self.symbol.parameter(owner: "Domain"))
            }
        }

        @Test
        func `Symbol prefix by hand`() {
            Self.record("Operation.Analysis.Symbol.prefix", expected: 0) { Benchmark.consume(Self.symbol.prefix) }
        }

        @Test
        func `Symbol transfers by hand`() {
            Self.record("Operation.Analysis.Symbol.transfers", expected: 0) {
                Benchmark.consume(Self.symbol.transfers)
            }
        }

        @Test
        func `Signature algebra by hand`() {
            Self.record("Operation.Signature.algebra", expected: 118) { Benchmark.consume(Self.signature.algebra) }
        }

        @Test
        func `Signature effects by hand`() {
            Self.record("Operation.Signature.effects", expected: 1) {
                Benchmark.consume(Self.signature.effects?.description)
            }
        }

        @Test
        func `Signature invocation by hand`() {
            Self.record("Operation.Signature.invocation", expected: 209) {
                Benchmark.consume(Self.signature.invocation.description)
            }
        }

        @Test
        func `Parameter label by hand`() {
            Self.record("Operation.Signature.Parameter.label", expected: 0) {
                Benchmark.consume(Self.parameter.label.text)
            }
        }

        @Test
        func `Parameter transfers by hand`() {
            Self.record("Operation.Signature.Parameter.transfers", expected: 0) {
                Benchmark.consume(Self.parameter.transfers)
            }
        }

        @Test
        func `Parameter isInout by hand`() {
            Self.record("Operation.Signature.Parameter.isInout", expected: 0) {
                Benchmark.consume(Self.parameter.isInout)
            }
        }
    }
#endif
