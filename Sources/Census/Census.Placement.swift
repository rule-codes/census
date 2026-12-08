public import GitHub

extension Census {
    /// Where a repository is held, as GitHub lists it: its owner and name, whether it is public, whether it is
    /// archived, and the class its own `.github/metadata.yaml` states, none for most. A placement says nothing of a
    /// repository's code: a private repository is placed and never read.
    public struct Placement: Hashable, Sendable {
        public let repository: GitHub.Repository.Slug
        public let visibility: GitHub.Repository.Visibility
        public let archived: Bool
        /// The class its metadata states; none when it states none, has no metadata, or its metadata cannot be read.
        public let `class`: Census.Repository.Class?

        public init(
            repository: GitHub.Repository.Slug,
            visibility: GitHub.Repository.Visibility,
            archived: Bool,
            class: Census.Repository.Class?
        ) {
            self.repository = repository
            self.visibility = visibility
            self.archived = archived
            self.class = `class`
        }
    }
}
