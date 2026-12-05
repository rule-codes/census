public import Cardinal
public import Git
public import Time

extension Census {
    /// How many findings one lint tool reported in one repository at one head, as a sweep measured it. A count is
    /// kept per repository, head and tool; it outlives the runs and revisions of the census. A tool that could not
    /// measure the repository has no count: it is not measured, and its findings are 0.
    public struct Lint: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID
        public let tool: Tool
        /// Whether the tool measured the repository; one that did not has no count.
        public let measured: Bool
        /// Its errors and warnings.
        public let findings: Cardinal
        /// Its notes, which no ratchet counts.
        public let notes: Cardinal
        /// The address of the workflow run that measured it.
        public let run: String
        /// When the sweep that measured it finished.
        public let at: Time.Instant

        public init(
            repository: Census.Repository.ID,
            head: Git.Object.ID,
            tool: Tool,
            measured: Bool = true,
            findings: Cardinal,
            notes: Cardinal = 0,
            run: String,
            at: Time.Instant
        ) {
            self.repository = repository
            self.head = head
            self.tool = tool
            self.measured = measured
            self.findings = measured ? findings : 0
            self.notes = measured ? notes : 0
            self.run = run
            self.at = at
        }
    }
}
