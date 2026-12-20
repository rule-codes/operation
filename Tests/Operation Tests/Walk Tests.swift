#if Walk
    import Either
    import Operation
    import Operation_Walk
    import Testing

    private enum Ledger {
        struct Request: Hashable, Sendable, Operation.Unary {
            var offset: Int
            var size: Int

            init(offset: Int, size: Int) {
                self.offset = offset
                self.size = size
            }

            init(_ field: Request) { self = field }
        }

        struct Slice: Operation.Page, Equatable, Sendable {
            var elements: [Int]
            var more: Bool
            var jump: Int?

            func next(after input: Request) -> Request? {
                guard more else { return nil }
                return Request(offset: jump ?? input.offset + elements.count, size: input.size)
            }
        }

        enum Failure: Swift::Error, Equatable {
            case torn
        }

        struct Entries: Sendable {
            var list: @Sendable (Request) async throws(Failure) -> Slice
        }

        enum List: Operation.Operable {
            typealias Input = Request
            typealias Output = Slice
            typealias Failure = Ledger.Failure
            typealias Owner = Entries

            static func run(_ owner: Entries, _ input: consuming Request) async throws(Ledger.Failure) -> Slice {
                try await owner.list(input)
            }
        }
    }

    extension Ledger.Entries {
        fileprivate static func counting(to count: Int) -> Self {
            Self(list: { request in
                let end = min(request.offset + request.size, count)
                return Ledger.Slice(elements: Array(request.offset..<end), more: end < count)
            })
        }
    }

    @Suite
    struct `Walk Tests` {
        private typealias Refusal = Either<Ledger.Failure, Operation.Walk.Error>

        @Test(.timeLimit(.minutes(1)))
        func `a walk reads every page from the first input on`() async throws {
            let limit = try #require(Operation.Walk.Limit(pages: 10, items: 100))
            let entries = try await Ledger.List.walk(on: .counting(to: 7), from: .init(offset: 1, size: 3), limit: limit)
            #expect(entries == [1, 2, 3, 4, 5, 6])
        }

        @Test(.timeLimit(.minutes(1)))
        func `a walk stops at its limit of pages and at its limit of items`() async throws {
            let ledger = Ledger.Entries.counting(to: 7)
            let first = Ledger.Request(offset: 0, size: 3)

            await #expect(throws: Refusal.right(.pages)) {
                try await Ledger.List.walk(on: ledger, from: first, limit: try #require(.init(pages: 2, items: 100)))
            }
            await #expect(throws: Refusal.right(.items)) {
                try await Ledger.List.walk(on: ledger, from: first, limit: try #require(.init(pages: 10, items: 5)))
            }
            #expect(try await Ledger.List.walk(on: ledger, from: first, limit: try #require(.init(pages: 3, items: 7))).count == 7)
            #expect(Operation.Walk.Limit(pages: 0, items: 1) == nil)
            #expect(Operation.Walk.Limit(pages: 1, items: 0) == nil)
        }

        @Test(.timeLimit(.minutes(1)))
        func `a walk refuses an input that a page names for the second time`() async throws {
            let ledger = Ledger.Entries(list: { request in
                Ledger.Slice(elements: [request.offset], more: true, jump: request.offset == 0 ? 1 : 0)
            })
            await #expect(throws: Refusal.right(.cycle)) {
                try await Ledger.List.walk(
                    on: ledger,
                    from: .init(offset: 0, size: 1),
                    limit: try #require(.init(pages: 10, items: 100))
                )
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a walk passes on the operation's failure`() async throws {
            let ledger = Ledger.Entries(list: { _ throws(Ledger.Failure) in throw .torn })
            await #expect(throws: Refusal.left(.torn)) {
                try await Ledger.List.walk(
                    on: ledger,
                    from: .init(offset: 0, size: 1),
                    limit: try #require(.init(pages: 1, items: 1))
                )
            }
        }
    }
#endif
