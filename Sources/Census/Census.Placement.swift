public import Cardinal
public import GitHub

extension Census {
    public struct Placement: Hashable, Sendable {
        public let repository: GitHub.Repository.Slug
        public let visibility: GitHub.Repository.Visibility
        public let archived: Bool
        public let description: String?
        public let statement: Census.Repository.Statement
        public let depth: Cardinal?

        public init(
            repository: GitHub.Repository.Slug,
            visibility: GitHub.Repository.Visibility,
            archived: Bool,
            description: String? = nil,
            statement: Census.Repository.Statement = .init(),
            depth: Cardinal? = nil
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
    public func at(depth: Cardinal?) -> Self {
        .init(repository: repository, visibility: visibility, archived: archived, description: description, statement: statement, depth: depth)
    }

    public var `class`: Census.Repository.Class? { statement.class }
}
