public import Cardinal
public import Git
public import Time

extension Census {
    public struct Loosening: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let commit: Git.Object.ID
        // swift-linter:disable:next raw concept
        // REASON: a path inside a repository, written with / on every platform, not a path of this machine.
        public let file: String
        public let line: Cardinal
        public let kind: String
        public let test: String
        public let named: Bool
        public let run: String
        public let at: Time.Instant

        public init(
            repository: Census.Repository.ID,
            commit: Git.Object.ID,
            // swift-linter:disable:next raw concept
            // REASON: a path inside a repository, written with / on every platform, not a path of this machine.
            file: String,
            line: Cardinal,
            kind: String,
            test: String,
            named: Bool,
            run: String,
            at: Time.Instant
        ) {
            self.repository = repository
            self.commit = commit
            self.file = file
            self.line = line
            self.kind = kind
            self.test = test
            self.named = named
            self.run = run
            self.at = at
        }
    }
}

extension Census.Loosening {
    public static var listed: Cardinal { 100 }
}
