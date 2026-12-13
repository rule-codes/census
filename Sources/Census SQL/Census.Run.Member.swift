#if SQL
    public import Census
    import GitHub
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Run {
        @Table("runMembers")
        public struct Member: SQL::SQL.Table, Equatable, Sendable {
            public let run: Int
            public let revision: Int
            public let origin: String?
            public let organization: String

            public init(run: Census.Run.ID, revision: Census.Revision.ID, repository: Census.Repository) {
                self.run = run.underlying
                self.revision = revision.underlying
                origin = repository.origin?.description.lowercased()
                organization = repository.organization.underlying.lowercased()
            }
        }
    }

    extension Census.Run.Member {
        public init(run: Census.Run.ID, carrying member: Self) {
            self.run = run.underlying
            revision = member.revision
            origin = member.origin
            organization = member.organization
        }
    }
#endif
