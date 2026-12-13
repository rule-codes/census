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

    extension Census.Run.Member {
        public static func of(_ run: Census.Run.ID) -> SQL::SQL.Where<Self> {
            Self.where { $0.run.eq(run.underlying) }
        }

        public static func revisions(in run: Census.Run.ID) -> some SQL::SQL.Statement<Int> {
            Self.where { $0.run.eq(run.underlying) }.select { $0.revision }
        }

        public static func owned(in run: Census.Run.ID) -> some SQL::SQL.Statement<(Int, String)> {
            Self.join(Census.Revision.Record.all) { $0.revision.eq($1.id) }
                .where { member, _ in member.run.eq(run.underlying) }
                .select { member, revision in (member.revision, revision.repository) }
        }

        public static var latest: some SQL::SQL.Statement<Int?> {
            Self.group { $0.revision }.select { $0.run.max() }
        }

        public static func removal(before oldest: Census.Run.ID) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.run < oldest.underlying }.delete()
        }

        public static func removal(of run: Census.Run.ID, repositories: [String]) -> SQL::SQL.DeleteOf<Self> {
            Self.where { member in
                member.run.eq(run.underlying)
                    && member.revision.in(Census.Revision.Record.where { $0.repository.lower().in(repositories) }.select { $0.id })
            }
            .delete()
        }
    }
#endif
