public import Cardinal
public import Git
public import Time

extension Census {
    public struct Lint: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID
        public let tool: Tool
        public let measured: Bool
        public let findings: Cardinal
        public let notes: Cardinal
        public let run: String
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
