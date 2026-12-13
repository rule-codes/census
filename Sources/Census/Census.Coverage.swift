public import Cardinal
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
        public let lines: Lines
        public let passed: Bool
        public let functions: [Function]

        public init(
            repository: Census.Repository.ID,
            head: Git.Object.ID,
            platform: String,
            run: String,
            at: Time.Instant,
            state: Census.Check.State,
            lines: Lines,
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
            self.passed = passed
            self.functions = functions
        }
    }
}

extension Census.Coverage {
    public var executed: Int { Int(executed: self) }

    public var never: Int { Int(never: self) }

    public var absent: Int { Int(absent: self) }

    public var targets: [String] { .init(targets: self) }
}

extension Int {
    init(executed coverage: Census.Coverage) {
        self = coverage.functions.count { $0.state == .executed }
    }

    init(never coverage: Census.Coverage) {
        self = coverage.functions.count { $0.state == .never }
    }

    init(absent coverage: Census.Coverage) {
        self = coverage.functions.count { $0.state == .absent }
    }
}

extension Array where Element == String {
    init(targets coverage: Census.Coverage) {
        var seen: Set<String> = []
        self = coverage.functions.map(\.target).filter { seen.insert($0).inserted }
    }
}
