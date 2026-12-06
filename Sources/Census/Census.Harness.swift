public import Time

extension Census {
    /// What one run of the harness recorded: a tool of rule run in each repository given to it, each change built and
    /// tested with the repositories below it and linted again, and kept only when the build and tests passed, the
    /// findings fell and no rule's count rose.
    public struct Harness: Hashable, Sendable {
        /// The tool it ran: `fix`, `rename` or `retire`.
        public let tool: String
        /// The address of the workflow run.
        public let run: String
        /// The commit of rule it ran.
        public let rule: String
        /// When it started.
        public let at: Time.Instant
        public let results: [Result]

        public init(tool: String, run: String, rule: String, at: Time.Instant, results: [Result]) {
            self.tool = tool
            self.run = run
            self.rule = rule
            self.at = at
            self.results = results
        }
    }
}
