public import Cardinal

extension Census.Sweep {
    /// What recording a sweep wrote: how many check rows and how many lint rows were inserted or replaced. A row the
    /// store holds from a later sweep is kept, and is not counted.
    public struct Recorded: Hashable, Sendable {
        public let checks: Cardinal
        public let lint: Cardinal

        public init(checks: Cardinal, lint: Cardinal) {
            self.checks = checks
            self.lint = lint
        }
    }
}
