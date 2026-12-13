public import Cardinal
public import Git
public import Time

extension Census {
    // UNFROZEN: A record of fields still being designed.
    public struct Conformances: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID
        public let platform: String
        public let run: String
        public let at: Time.Instant
        public let state: Census.Check.State
        public let types: Cardinal
        public let answers: [Answer]

        public init(
            repository: Census.Repository.ID,
            head: Git.Object.ID,
            platform: String,
            run: String,
            at: Time.Instant,
            state: Census.Check.State,
            types: Cardinal,
            answers: [Answer]
        ) {
            self.repository = repository
            self.head = head
            self.platform = platform
            self.run = run
            self.at = at
            self.state = state
            self.types = types
            self.answers = answers
        }
    }
}

extension Census.Conformances {
    public var findings: [Answer] { answers.filter { !$0.finding.isEmpty } }

    public func count(_ finding: String) -> Cardinal { Cardinal(UInt(answers.count { $0.finding == finding })) }

    public var unknown: Int { answers.count { $0.state == "unknown" } }

    public var absent: Int { answers.count { $0.state == "absent" } }
}
