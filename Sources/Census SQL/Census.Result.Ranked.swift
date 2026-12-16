#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Result {
        @Table("rankedResults")
        public struct Ranked: SQL::SQL.Table, Equatable, Sendable {
            public let sweep: Int
            public let repository: String
            public let rank: Int
        }
    }

    extension Census.Sweep {
        @Table("keptSweeps")
        public struct Kept: SQL::SQL.Table, Equatable, Sendable {
            public let id: Int
        }
    }

    extension Census.Sweep.Kept {
        public static func statement(_ keeping: Census.Sweep.Keeping) -> some SQL::SQL.Query.Partial<Self> {
            Census.Result.Record
                .group { $0.sweep }
                .having { keeping.keeps($0.sweep) }
                .select { Columns(id: $0.sweep) }
        }
    }

    extension Census.Result.Ranked {
        public static func statement(kinds: [String]) -> some SQL::SQL.Query.Partial<Self> {
            Census.Result.Record
                .join(Census.Sweep.Record.all) { r, s in r.sweep.eq(s.id) && s.kind.in(kinds) }
                .select { r, s in
                    Columns(
                        sweep: r.sweep,
                        repository: r.repository,
                        rank: SQL::SQL.Window.rowNumber().over {
                            $0.partition(by: s.kind).partition(by: r.repository).order(by: s.at.desc()).order(by: s.id.desc())
                        }
                    )
                }
        }
    }

    extension Census.Result.Record {
        public static func removal(superseded keeping: Census.Sweep.Keeping) -> some SQL::SQL.Statement<()> {
            SQL::SQL.With {
                Census.Result.Ranked.statement(kinds: keeping.kinds)
                Census.Sweep.Kept.statement(keeping)
            } query: {
                Self.where { row in
                    Census.Result.Ranked
                        .where { k in
                            let same: some SQL::SQL.Query.Expression<Bool> = k.sweep.eq(row.sweep) && k.repository.eq(row.repository)
                            return same && k.rank.gt(1) && !Census.Sweep.Kept.where { $0.id.eq(k.sweep) }.exists()
                        }
                        .exists()
                }
                .delete()
            }
        }
    }

    extension Census.Sweep.Job.Record {
        public static func removal(outside keeping: Census.Sweep.Keeping) -> SQL::SQL.DeleteOf<Self> {
            Self.where { !keeping.keeps($0.sweep) }.delete()
        }
    }

    extension Census.Lint.Total.Record {
        public static func removal(outside keeping: Census.Sweep.Keeping) -> SQL::SQL.DeleteOf<Self> {
            Self.where { !keeping.keeps($0.sweep) }.delete()
        }
    }
#endif
