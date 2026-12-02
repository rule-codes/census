public import Tagged
public import Time

extension Census {
    /// A run: the revisions read together, one per repository. Fleet rules are asked of a run.
    public struct Run: Hashable, Sendable {
        public let id: ID
        /// What its reader called it.
        public let name: String
        /// When it was read, as its reader said.
        public let at: Time.Instant

        public init(id: ID, name: String, at: Time.Instant) {
            self.id = id
            self.name = name
            self.at = at
        }
    }
}

extension Census.Run {
    /// A stored run's number, counted up from 1 in the order runs were ingested.
    public typealias ID = Tagged<Census.Run, Int>
}
