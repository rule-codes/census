public import GitHub

extension Census {
    /// A repository in census's inventory: where it is held, as GitHub lists it (its owner and name, whether it is
    /// public, whether it is archived), and what the inventory states of it, ``Census/Repository/Statement``. A
    /// placement says nothing of a repository's code: a private repository is placed and never read. Its depth is the
    /// run's, not the listing's.
    public struct Placement: Hashable, Sendable {
        public let repository: GitHub.Repository.Slug
        public let visibility: GitHub.Repository.Visibility
        public let archived: Bool
        /// What the repository is, in one line, as GitHub lists it; none when GitHub states none.
        public let description: String?
        /// What the inventory states of it.
        public let statement: Census.Repository.Statement
        /// Where its root package sits in the latest run, ``Census/Graph/depths``; none when the run places no
        /// library of it. It is never stored.
        public let depth: Int?

        public init(
            repository: GitHub.Repository.Slug,
            visibility: GitHub.Repository.Visibility,
            archived: Bool,
            description: String? = nil,
            statement: Census.Repository.Statement = .init(),
            depth: Int? = nil
        ) {
            self.repository = repository
            self.visibility = visibility
            self.archived = archived
            self.description = description
            self.statement = statement
            self.depth = depth
        }
    }
}

extension Census.Placement {
    /// The placement with `depth`.
    public func at(depth: Int?) -> Self {
        .init(repository: repository, visibility: visibility, archived: archived, description: description, statement: statement, depth: depth)
    }

    /// The class the inventory states of it; none when it states none.
    public var `class`: Census.Repository.Class? { statement.class }
}
