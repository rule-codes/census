#if SQL
    public import Census
    public import SQL

    extension Census.Result {
        public enum Newer: SQL::SQL.Alias {}
        public enum Later: SQL::SQL.Alias {}
    }

    extension Census.Result.Record {
        public static func removal(superseded kind: String, outside kept: [Int]) -> SQL::SQL.DeleteOf<Self> {
            let newer = Census.Result.Record.all.as(Census.Result.Newer.self)
            let sweeps = Census.Sweep.Record.all
            let later = Census.Sweep.Record.all.as(Census.Result.Later.self)
            return Self.where { r in
                let own =
                    sweeps
                    .where { s in s.id.eq(r.sweep) && s.kind.eq(kind) }
                    .exists()
                let superseded =
                    newer
                    .join(later) { n, l in n.sweep.eq(l.id) && l.kind.eq(kind) }
                    .join(sweeps) { n, l, s in
                        let same: some SQL::SQL.Query.Expression<Bool> = n.repository.eq(r.repository) && s.id.eq(r.sweep)
                        let after: some SQL::SQL.Query.Expression<Bool> = l.at.gt(s.at) || (l.at.eq(s.at) && l.id.gt(s.id))
                        return same && after
                    }
                    .exists()
                return !r.sweep.in(kept) && own && superseded
            }
            .delete()
        }
    }
#endif
