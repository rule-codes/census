#if SQL
    public import Census
    import GitHub
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Run {
        /// One revision a run read, with where its checkout was hosted when the run read it: where a repository lives
        /// is no fact of its commit. Both are lowercased, as GitHub compares owner and repository names, and as a
        /// dependency's `repository` is.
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
        /// `member` as a member of `run`: the same revision, hosted where it was when it was read.
        public init(run: Census.Run.ID, carrying member: Self) {
            self.run = run.underlying
            revision = member.revision
            origin = member.origin
            organization = member.organization
        }
    }
#endif
