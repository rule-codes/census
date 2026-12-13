#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Requirement {
        @Table("targetDependencies")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let target: String
            public let kind: String
            public let name: String
            public let provider: String?
            public let platforms: String
            public let traits: String

            public init(_ dependency: Census.Requirement, revision: Census.Revision.ID) {
                self.revision = revision.underlying
                package = dependency.package.underlying
                target = dependency.target.underlying
                kind = dependency.kind.rawValue
                name = dependency.name
                provider = dependency.provider?.underlying
                platforms = Census.Stored.list(dependency.platforms)
                traits = Census.Stored.list(dependency.traits)
            }
        }
    }

    extension Census.Requirement.Record {
        public static func removal(of revisions: [Int]) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.revision.in(revisions) }.delete()
        }
    }
#endif
