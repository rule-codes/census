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

extension Census.Placement {
    public static func renames(of placements: [Census.Placement]) -> [String: Census.Repository.ID] {
        var current: [String: Census.Repository.ID] = [:]
        for placement in placements {
            for former in placement.statement.former {
                current[former.lowercased()] = Census.Repository.ID(placement.repository.description)
            }
        }
        return current
    }
}
