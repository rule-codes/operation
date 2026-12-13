#if Walk
    public import Either
    public import Operation

    extension Operation.Operable
    where
        Output: Operation.Page,
        Input: Operation.Unary,
        Input.Field == Output.Input,
        Output.Input: Hashable
    {
        public static func walk(
            on owner: Owner,
            from first: Output.Input,
            limit: Operation.Walk.Limit
        ) async throws(Either<Failure, Operation.Walk.Error>) -> [Output.Element] {
            var elements: [Output.Element] = []
            var asked: Set<Output.Input> = []
            var current: Output.Input? = first
            var pages: UInt = 0

            while let request = current {
                guard pages < limit.pages else { throw .right(.pages) }
                guard asked.insert(request).inserted else { throw .right(.cycle) }

                let page: Output
                do throws(Failure) {
                    page = try await run(owner, Input(request))
                } catch {
                    throw .left(error)
                }
                pages += 1

                elements += page.elements
                guard UInt(elements.count) <= limit.items else { throw .right(.items) }

                current = page.next(after: request)
            }

            return elements
        }
    }
#endif
