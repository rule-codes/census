#if Store
    public import Cardinal
    import Tagged
    import Time
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Retaining: Sendable {
            public let sweeps: Cardinal

            public init(newest sweeps: Cardinal) {
                self.sweeps = sweeps
            }
        }
    }

    extension Census.Query.Retaining: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            let newest = Swift.Int(clamping: sweeps)
            let kinds = Census.Check.Kind.allCases.filter(\.isPlatform).map(\.rawValue)
            let starts = try Census.Sweep.Record.latest(kinds: kinds).fetch.all(connection).compactMap { kind, at in
                at.map { at in
                    let day = Swift.Int64(Census.Result.Day.day(at.seconds).underlying)
                    return (kind: kind, at: Time.Instant(secondsSinceUnixEpoch: day * 86_400))
                }
            }
            let keeping = Census.Sweep.Keeping(kinds: kinds, newest: newest, starts: starts)
            try Census.Result.Record.removal(superseded: keeping).execute(connection)
            try Census.Sweep.Job.Record.removal(outside: keeping).execute(connection)
            try Census.Lint.Total.Record.removal(outside: keeping).execute(connection)
        }
    }
#endif
