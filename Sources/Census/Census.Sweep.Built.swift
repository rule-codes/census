extension Census.Sweep {
    public struct Built: Hashable, Sendable {
        public let sweep: Held
        public let results: [Census.Result]

        public init(sweep: Held, results: [Census.Result]) {
            self.sweep = sweep
            self.results = results
        }
    }
}
