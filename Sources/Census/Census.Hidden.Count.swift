public import Cardinal
public import Git
public import Time

extension Census.Hidden {
    public struct Count: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID
        public let functions: Cardinal
        public let hidden: Cardinal
        public let unknown: Cardinal
        public let clean: Cardinal
        public let sources: Census.Hidden.Sources
        public let run: String
        public let at: Time.Instant

        public init(
            repository: Census.Repository.ID,
            head: Git.Object.ID,
            functions: Cardinal,
            hidden: Cardinal,
            unknown: Cardinal,
            clean: Cardinal,
            sources: Census.Hidden.Sources,
            run: String,
            at: Time.Instant
        ) {
            self.repository = repository
            self.head = head
            self.functions = functions
            self.hidden = hidden
            self.unknown = unknown
            self.clean = clean
            self.sources = sources
            self.run = run
            self.at = at
        }
    }
}
