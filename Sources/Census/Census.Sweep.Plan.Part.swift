extension Census.Sweep.Plan {
    public struct Part: Hashable, Sendable {
        public let id: String
        public let repositories: [Census.Repository.ID]

        public init(id: String, repositories: [Census.Repository.ID]) {
            self.id = id
            self.repositories = repositories
        }
    }
}
