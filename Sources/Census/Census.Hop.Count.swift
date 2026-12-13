public import Cardinal
public import Git
public import Time

extension Census.Hop {
    public struct Count: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID
        public let functions: Cardinal
        public let switches: Cardinal
        public let spawns: Cardinal
        public let unknown: Cardinal
        public let neither: Cardinal
        public let run: String
        public let at: Time.Instant

        public init(
            repository: Census.Repository.ID,
            head: Git.Object.ID,
            functions: Cardinal,
            switches: Cardinal,
            spawns: Cardinal,
            unknown: Cardinal,
            neither: Cardinal,
            run: String,
            at: Time.Instant
        ) {
            self.repository = repository
            self.head = head
            self.functions = functions
            self.switches = switches
            self.spawns = spawns
            self.unknown = unknown
            self.neither = neither
            self.run = run
            self.at = at
        }
    }
}
