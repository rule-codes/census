public import Cardinal

extension Census.Sweep {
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
