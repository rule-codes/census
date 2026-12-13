public import GitHub

extension Census.Placement {
    public struct Rename: Hashable, Sendable {
        public let former: GitHub.Repository.Slug
        public let repository: GitHub.Repository.Slug

        public init(of former: GitHub.Repository.Slug, to repository: GitHub.Repository.Slug) {
            self.former = former
            self.repository = repository
        }
    }
}
