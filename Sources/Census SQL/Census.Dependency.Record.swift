#if SQL
    public import Census
    import GitHub
    import Package_Manager_Model
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Dependency {
        @Table("packageDependencies")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let identity: String
            public let kind: String
            public let location: String
            public let requirement: String
            public let traits: String
            /// The origin its location names, lowercased, which a fleet rule joins to the run's repositories.
            public let repository: String?
            /// The traits of the declaring package under which it asks for one of its traits, as a JSON array.
            public let conditions: String

            public init(_ dependency: Census.Dependency, revision: Census.Revision.ID) {
                self.revision = revision.underlying
                package = dependency.package.underlying
                identity = dependency.identity.underlying
                kind = dependency.kind.rawValue
                location = dependency.location
                requirement = dependency.requirement
                traits = Census.Stored.list(dependency.traits)
                repository = GitHub.Repository.Slug(dependency)?.description.lowercased()
                conditions = Census.Stored.list(dependency.conditions)
            }
        }
    }
#endif
