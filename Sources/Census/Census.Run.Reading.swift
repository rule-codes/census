public import Time

extension Census.Run {
    /// What one run read: each revision with its facts. It becomes a run when a store ingests it.
    public struct Reading: Hashable, Sendable {
        public let name: String
        /// When the run was read. The caller says: nothing here reads a clock.
        public let at: Time.Instant
        public var revisions: [Census.Revision.Facts]
        /// The run's references as its reader resolved them across the run's packages. They are the run's, not a
        /// revision's: a store keeps none of them.
        public var resolved: [Census.Reference.Resolved]
        public var unresolved: [Census.Reference.Unresolved]

        public init(
            name: String,
            at: Time.Instant,
            revisions: [Census.Revision.Facts],
            resolved: [Census.Reference.Resolved] = [],
            unresolved: [Census.Reference.Unresolved] = []
        ) {
            self.name = name
            self.at = at
            self.resolved = resolved
            self.unresolved = unresolved
            self.revisions = revisions
        }
    }
}
