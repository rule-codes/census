#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged
    import Version

    extension Census.Package {
        @Table("packages")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let name: String
            public let isNested: Bool
            public let isFixture: Bool
            public let tools: String

            public init(_ package: Census.Package, of repository: Census.Repository.ID, revision: Census.Revision.ID) {
                self.revision = revision.underlying
                self.package = package.id.underlying
                name = package.name.underlying
                isNested = package.isNested
                isFixture = Census.Package.isFixture(package.id, of: repository)
                tools = package.tools.description
            }
        }
    }

    extension Census.Package.Record {
        public static func removal(of revisions: [Int]) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.revision.in(revisions) }.delete()
        }
    }
#endif
