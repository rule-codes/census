public import Cardinal
public import Git
public import Time

extension Census.Hop {
    /// How many Swift functions of a repository's package, in a release build at one head, can change executor (a call
    /// that reaches `swift_task_switch`), start a task and change no executor, reach code the count cannot see, and do
    /// neither. A switch to the executor a task is already on makes no hop, so `switches` is an upper bound.
    public struct Count: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID
        public let functions: Cardinal
        public let switches: Cardinal
        public let spawns: Cardinal
        public let unknown: Cardinal
        public let neither: Cardinal
        /// The address of the workflow run that counted it.
        public let run: String
        /// When the sweep that counted it finished.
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
