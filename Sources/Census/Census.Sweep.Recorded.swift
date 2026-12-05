public import Cardinal

extension Census.Sweep {
    /// What recording a sweep wrote: how many check rows and lint rows were inserted or replaced, and how many of its
    /// results were kept. A row the store holds from a later sweep is kept, and is not counted; a sweep recorded
    /// before keeps no result again, and one older than the 14 days of results keeps none.
    public struct Recorded: Hashable, Sendable {
        public let checks: Cardinal
        public let lint: Cardinal
        public let results: Cardinal

        public init(checks: Cardinal, lint: Cardinal, results: Cardinal = 0) {
            self.checks = checks
            self.lint = lint
            self.results = results
        }
    }
}
