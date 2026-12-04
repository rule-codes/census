public import Git
public import Tagged

extension Census {
    /// A repository as it was read: at one commit, with or without uncommitted changes. Facts belong to a revision.
    public struct Revision: Hashable, Sendable {
        public let repository: Census.Repository
        public let commit: Git.Object.ID
        /// Whether the working tree differed from the commit. A dirty revision's facts are not the commit's.
        public let dirty: Bool

        public init(repository: Census.Repository, commit: Git.Object.ID, dirty: Bool = false) {
            self.repository = repository
            self.commit = commit
            self.dirty = dirty
        }
    }
}

extension Census.Revision {
    /// A stored revision's number, counted up from 1 in the order revisions were stored.
    public typealias ID = Tagged<Census.Revision, Int>
}
