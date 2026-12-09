public import Cardinal
public import Tagged

extension Census.Thinning {
    /// A low-level framework or low-depth library module imported directly across multiple downstream repositories.
    public struct RepeatedImport: Hashable, Sendable {
        public let module: String
        public let kind: Kind
        public let depth: Int?
        public let repositories: [Census.Repository.ID]
        public let targets: Cardinal
        public let files: Cardinal

        public init(
            module: String,
            kind: Kind,
            depth: Int?,
            repositories: [Census.Repository.ID],
            targets: Cardinal,
            files: Cardinal
        ) {
            self.module = module
            self.kind = kind
            self.depth = depth
            self.repositories = repositories
            self.targets = targets
            self.files = files
        }
    }
}
