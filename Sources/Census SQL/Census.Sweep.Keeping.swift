#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Time

    extension Census.Sweep {
        public enum Other: SQL::SQL.Alias {}

        public struct Keeping: Sendable {
            public let kinds: [String]
            public let newest: Int
            public let starts: [(kind: String, at: Time.Instant)]

            public init(kinds: [String], newest: Int, starts: [(kind: String, at: Time.Instant)]) {
                self.kinds = kinds
                self.newest = newest
                self.starts = starts
            }
        }
    }

    extension Census.Sweep.Keeping {
        public func keeps(_ sweep: some SQL::SQL.Query.Expression<Int>) -> some SQL::SQL.Query.Expression<Bool> {
            Census.Sweep.Record
                .where { s in s.id.eq(sweep) && s.kind.in(kinds) }
                .where { s in
                    let newer = Census.Sweep.Record.all.as(Census.Sweep.Other.self)
                        .where { $0.kind.eq(s.kind) }
                        .order { ($0.at.desc(), $0.id.desc()) }
                        .limit(newest)
                        .select { $0.id }
                    return starts.reduce(SQL::SQL.Expression<Bool>(s.id.in(newer))) { kept, start in
                        let day: some SQL::SQL.Query.Expression<Bool> = s.kind.eq(start.kind) && s.at.gte(start.at)
                        return SQL::SQL.Expression(kept || day)
                    }
                }
                .exists()
        }
    }

    extension Census.Sweep.Record {
        public static func latest(kinds: [String]) -> some SQL::SQL.Statement<(String, Time.Instant?)> {
            Self.where { $0.kind.in(kinds) }.group { $0.kind }.select { ($0.kind, $0.at.max()) }
        }
    }
#endif
