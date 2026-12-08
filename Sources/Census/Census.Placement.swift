public import GitHub

extension Census {
    /// Where a repository is held, as GitHub lists it: its owner and name, whether it is public, whether it is
    /// archived, and the class its own `.github/metadata.yaml` states, none for most. A placement says nothing of a
    /// repository's code: a private repository is placed and never read. Its depth is the run's, not the listing's.
    public struct Placement: Hashable, Sendable {
        public let repository: GitHub.Repository.Slug
        public let visibility: GitHub.Repository.Visibility
        public let archived: Bool
        /// The class its metadata states; none when it states none, has no metadata, or its metadata cannot be read.
        public let `class`: Census.Repository.Class?
        /// Where its root package sits in the latest run, ``Census/Graph/depths``; none when the run places no
        /// library of it. It is never stored.
        public let depth: Int?

        public init(
            repository: GitHub.Repository.Slug,
            visibility: GitHub.Repository.Visibility,
            archived: Bool,
            class: Census.Repository.Class?,
            depth: Int? = nil
        ) {
            self.repository = repository
            self.visibility = visibility
            self.archived = archived
            self.class = `class`
            self.depth = depth
        }
    }
}

extension Census.Placement {
    /// The placement with `depth`.
    public func at(depth: Int?) -> Self {
        .init(repository: repository, visibility: visibility, archived: archived, class: `class`, depth: depth)
    }
}
