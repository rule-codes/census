public import Tagged

extension Census {
    public struct Candidate: Hashable, Sendable {
        public let kind: Census.Revision.ID
        public let parent: Census.Revision.ID

        public init(kind: Census.Revision.ID, parent: Census.Revision.ID) {
            self.kind = kind
            self.parent = parent
        }
    }
}
