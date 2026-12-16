#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Time

    extension Census.Result {
        @Table("timedResults")
        public struct Timed: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let state: String
            public let testSeconds: Int?
            public let rank: Int
            public let timed: Int
        }
    }

    extension Census.Result.Timed {
        public static func statement(kind: String, from: Time.Instant, to: Time.Instant) -> some SQL::SQL.Query.Partial<Self> {
            let states = Census.Check.State.allCases.map(\.rawValue)
            return Census.Result.Record
                .join(Census.Sweep.Record.all) { r, s in
                    let kinded: some SQL::SQL.Query.Expression<Bool> = r.sweep.eq(s.id) && s.kind.eq(kind)
                    return kinded && s.at.gte(from) && s.at.lt(to)
                }
                .where { r, _ in r.state.in(states) }
                .select { r, _ in
                    Columns(
                        repository: r.repository,
                        state: r.state,
                        testSeconds: r.testSeconds,
                        rank: SQL::SQL.Window.rowNumber().over {
                            $0.partition(by: r.repository).partition(by: r.testSeconds.is(nil)).order(by: r.testSeconds)
                        },
                        timed: SQL::SQL.Window.Function(aggregate: r.testSeconds.count()).over { $0.partition(by: r.repository) }
                    )
                }
        }
    }

    extension Census.Result.Day.Record {
        public static func summary(kind: String, day: Census.Result.Day.Number) -> SQL::SQL.InsertOf<Self> {
            let from = Time.Instant(secondsSinceUnixEpoch: Int64(day.underlying) * 86_400)
            let to = Time.Instant(secondsSinceUnixEpoch: Int64(day.underlying + 1) * 86_400)
            let green = Census.Check.State.green.rawValue
            let red = Census.Check.State.red.rawValue
            return Self.insert(
                { ($0.repository, $0.kind, $0.day, $0.sweeps, $0.green, $0.red, $0.median, $0.longest) },
                select: {
                    SQL::SQL.With {
                        Census.Result.Timed.statement(kind: kind, from: from, to: to)
                    } query: {
                        Census.Result.Timed
                            .group { $0.repository }
                            .select { t in
                                let lower: some SQL::SQL.Query.Expression<Bool> = t.rank.eq(t.timed - t.timed / 2)
                                return (
                                    t.repository,
                                    kind,
                                    day.underlying,
                                    t.repository.count(),
                                    t.state.count(filter: t.state.eq(green)),
                                    t.state.count(filter: t.state.eq(red)),
                                    t.testSeconds.max(filter: lower),
                                    t.testSeconds.max()
                                )
                            }
                    }
                },
                onConflict: { ($0.repository, $0.kind, $0.day) },
                doUpdate: { row, excluded in
                    row.sweeps = excluded.sweeps
                    row.green = excluded.green
                    row.red = excluded.red
                    row.median = excluded.median
                    row.longest = excluded.longest
                }
            )
        }
    }
#endif
