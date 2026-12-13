public import Time

extension Census.Run {
    public struct Reading: Hashable, Sendable {
        public let name: String
        public let at: Time.Instant
        public var revisions: [Census.Revision.Facts]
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
