public import Time

extension Census {
    /// What one sweep recorded: one workflow run that built and tested every repository on one kind of build, and on
    /// some Linux sweeps also counted each repository's lint findings.
    public struct Sweep: Hashable, Sendable {
        public let kind: Census.Check.Kind
        /// The address of the workflow run.
        public let run: String
        /// When it finished.
        public let at: Time.Instant
        public let checks: [Census.Check]
        public let lint: [Census.Lint]

        public init(kind: Census.Check.Kind, run: String, at: Time.Instant, checks: [Census.Check], lint: [Census.Lint]) {
            self.kind = kind
            self.run = run
            self.at = at
            self.checks = checks
            self.lint = lint
        }
    }
}
