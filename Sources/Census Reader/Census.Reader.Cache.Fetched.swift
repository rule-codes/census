public import Census
public import GitHub_Standard
public import Git_Standard

extension Census.Reader.Cache {
    /// One repository of the cache after a fetch: where its clone's head is, and what the fetch did.
    public struct Fetched: Swift.Hashable, Swift.Sendable {
        public let repository: GitHub.Repository.Slug
        public let head: Git.Object.ID
        public let change: Change

        public init(repository: GitHub.Repository.Slug, head: Git.Object.ID, change: Change) {
            self.repository = repository
            self.head = head
            self.change = change
        }
    }
}
