public import Cardinal
public import Git
public import Time

extension Census.Lint {
    /// How many findings of one rule, at one severity, one lint tool reported in one repository at one head. Only the
    /// latest lint of each repository and tool is kept by rule: a rule that fell to zero has no count.
    public struct Count: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID
        public let tool: Census.Lint.Tool
        /// The rule, as the tool names it, such as `forwarder` or `vertical_whitespace_between_cases`.
        public let rule: String
        public let severity: Census.Lint.Severity
        public let findings: Cardinal
        public let run: String
        public let at: Time.Instant

        public init(
            repository: Census.Repository.ID,
            head: Git.Object.ID,
            tool: Census.Lint.Tool,
            rule: String,
            severity: Census.Lint.Severity,
            findings: Cardinal,
            run: String,
            at: Time.Instant
        ) {
            self.repository = repository
            self.head = head
            self.tool = tool
            self.rule = rule
            self.severity = severity
            self.findings = findings
            self.run = run
            self.at = at
        }
    }
}
