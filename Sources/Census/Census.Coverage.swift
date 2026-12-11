public import Git
public import Time

extension Census {
    // UNFROZEN: A record of fields still being designed.
    public struct Coverage: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID
        public let platform: String
        public let run: String
        public let at: Time.Instant
        public let state: Census.Check.State
        public let lines: Int
        public let executedLines: Int
        public let passed: Bool
        public let functions: [Function]

        public init(
            repository: Census.Repository.ID,
            head: Git.Object.ID,
            platform: String,
            run: String,
            at: Time.Instant,
            state: Census.Check.State,
            lines: Int,
            executedLines: Int,
            passed: Bool,
            functions: [Function]
        ) {
            self.repository = repository
            self.head = head
            self.platform = platform
            self.run = run
            self.at = at
            self.state = state
            self.lines = lines
            self.executedLines = executedLines
            self.passed = passed
            self.functions = functions
        }
    }
}

extension Census.Coverage {
    public var executed: Int { functions.count { $0.state == .executed } }

    public var never: Int { functions.count { $0.state == .never } }

    public var absent: Int { functions.count { $0.state == .absent } }

    public var targets: [String] {
        var seen: Set<String> = []
        return functions.map(\.target).filter { seen.insert($0).inserted }
    }
}
