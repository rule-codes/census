public import Git
public import Tagged

extension Census {
    public struct Revision: Hashable, Sendable {
        public let repository: Census.Repository
        public let commit: Git.Object.ID
        public let dirty: Bool

        public init(repository: Census.Repository, commit: Git.Object.ID, dirty: Bool = false) {
            self.repository = repository
            self.commit = commit
            self.dirty = dirty
        }
    }
}

extension Census.Revision {
    public typealias ID = Tagged<Census.Revision, Int>
}
