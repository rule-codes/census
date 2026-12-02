public import Tagged

extension Census.Graph {
    /// A kind and its parent: the library `kind` declares a public type, typealias or macro whose concept is the one
    /// its name claims, and takes `parent`, the library whose name claims the concept of the path around it.
    public struct Candidate: Hashable, Sendable {
        public let kind: Census.Revision.ID
        public let parent: Census.Revision.ID

        public init(kind: Census.Revision.ID, parent: Census.Revision.ID) {
            self.kind = kind
            self.parent = parent
        }
    }
}
