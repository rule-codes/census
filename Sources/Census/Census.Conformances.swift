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
    public var findings: [Answer] { .init(findings: self) }

    public func count(_ finding: String) -> Cardinal { Self.count(self, finding) }

    public var unknown: Int { Int(unknown: self) }

    public var absent: Int { Int(absent: self) }

    static func count(_ conformances: Self, _ finding: String) -> Cardinal {
        Cardinal(UInt(conformances.answers.count { $0.finding == finding }))
    }
}

extension Array where Element == Census.Conformances.Answer {
    init(findings conformances: Census.Conformances) {
        self = conformances.answers.filter { !$0.finding.isEmpty }
    }
}

extension Int {
    init(unknown conformances: Census.Conformances) {
        self = conformances.answers.count { $0.state == "unknown" }
    }

    init(absent conformances: Census.Conformances) {
        self = conformances.answers.count { $0.state == "absent" }
    }
}
