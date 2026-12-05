public import Cardinal
public import Git
public import Time

extension Census {
    /// How many findings one lint tool reported in one repository at one head, as a sweep measured it. A count is
    /// kept per repository, head and tool; it outlives the runs and revisions of the census.
    public struct Lint: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID
        public let tool: Tool
        public let findings: Cardinal
        /// The address of the workflow run that measured it.
        public let run: String
        /// When the sweep that measured it finished.
        public let at: Time.Instant

        public init(
            repository: Census.Repository.ID,
            head: Git.Object.ID,
            tool: Tool,
            findings: Cardinal,
            run: String,
            at: Time.Instant
        ) {
            self.repository = repository
            self.head = head
            self.tool = tool
            self.findings = findings
            self.run = run
            self.at = at
        }
    }
}
