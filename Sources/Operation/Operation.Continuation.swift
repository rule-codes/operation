extension Operation {
    class Continuation {
        private var earlier: Operation.Continuation?

        init(after earlier: Operation.Continuation?) {
            self.earlier = earlier
        }

        deinit {
            var next = earlier.take()
            while isKnownUniquelyReferenced(&next) {
                next = next?.earlier.take()
            }
        }
    }
}
