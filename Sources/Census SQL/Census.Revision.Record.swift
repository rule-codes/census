#if SQL
    public import Census
    import Git
    import GitHub
    import Package
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Revision {
        @Table("repositoryRevisions")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let id: Int
            public let repository: String
            public let `class`: String?
            public let description: String?
            public let concept: String
            public let head: String
            public let reader: Int
            public let dirty: Bool

            public init(_ facts: Census.Revision.Facts, id: Census.Revision.ID) {
                let revision = facts.revision
                self.id = id.underlying
                repository = revision.repository.id.underlying
                `class` = facts.class?.rawValue
                description = facts.description
                concept = Package::Package.Concept(revision.repository.id).text
                head = revision.commit.rawValue
                reader = Census.Revision.Facts.version.underlying
                dirty = revision.dirty
            }
        }
    }

    extension Census.Revision.Record {
        public static func descriptions(in run: Census.Run.ID) -> some SQL::SQL.Statement<(String, String?)> {
            Self.join(Census.Run.Member.all) { $0.id.eq($1.revision) && $1.run.eq(run.underlying) }
                .where { revision, _ in revision.description.isNot(nil) }
                .select { revision, _ in (revision.repository, revision.description) }
        }
    }

    extension Census.Revision.Record {
        public static func unclassing(_ repository: String) -> SQL::SQL.UpdateOf<Self> {
            let lowered = repository.lowercased()
            return Self.where { $0.repository.lower().eq(lowered) }.update { $0.class = Swift.String?.none }
        }
    }

    extension Census.Revision.Record {
        public static var latest: some SQL::SQL.Statement<Int?> {
            Self.select { $0.id.max() }
        }

        public static func clean(in repositories: [String]) -> some SQL::SQL.Statement<(Int, String, String, Int)> {
            Self.where { !$0.dirty && $0.repository.in(repositories) }.select { ($0.id, $0.repository, $0.head, $0.reader) }
        }

        public static func heads(in run: Census.Run.ID) -> some SQL::SQL.Statement<(String, String)> {
            Self.where { !$0.dirty && $0.reader.eq(Census.Revision.Facts.version.underlying) && $0.id.in(Census.Run.Member.revisions(in: run)) }
                .select { ($0.repository, $0.head) }
        }

        public static func repositories(in run: Census.Run.ID) -> some SQL::SQL.Statement<String> {
            Self.where { $0.id.in(Census.Run.Member.revisions(in: run)) }.select { $0.repository }
        }

        public static var orphans: some SQL::SQL.Statement<Int> {
            Self.where { revision in !Census.Run.Member.where { $0.revision.eq(revision.id) }.exists() }.select { $0.id }
        }

        public static func removal(of ids: [Int]) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.id.in(ids) }.delete()
        }

        public static func stamping(from first: Census.Revision.ID) -> SQL::SQL.UpdateOf<Self> {
            Self.where { revision in
                revision.id >= first.underlying
                    && Census.Placement.Record.where { placement in
                        (placement.owner + "/" + placement.name.lower()).eq(revision.repository.lower()) && placement.class.isNot(nil)
                    }
                    .exists()
            }
            .update { revision in
                revision.class = Census.Placement.Record.where { placement in
                    (placement.owner + "/" + placement.name.lower()).eq(revision.repository.lower())
                }
                .select { $0.class }
            }
        }
    }
#endif
