#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Failure {
        @Table("failures")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let reason: String
            public let isFixture: Bool

            public init(_ failure: Census.Failure, revision: Census.Revision.ID, repository: Census.Repository.ID) {
                self.revision = revision.underlying
                package = failure.package.underlying
                reason = failure.reason
                isFixture = Census.Package.isFixture(failure.package, of: repository)
            }
        }
    }

    extension Census.Failure.Record {
        public static func removal(of revisions: [Int]) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.revision.in(revisions) }.delete()
        }
    }
#endif
