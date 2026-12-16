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
            var kept: [Swift.Int] = []
            for kind in Census.Check.Kind.allCases where kind.isPlatform {
                guard let latest = try Census.Sweep.Record.latest(kind: kind.rawValue).fetch.one(connection).flatMap({ $0 }) else { continue }
                let day = Swift.Int64(Census.Result.Day.day(latest.seconds).underlying)
                let from = Time.Instant(secondsSinceUnixEpoch: day * 86_400)
                let to = Time.Instant(secondsSinceUnixEpoch: (day + 1) * 86_400)
                var own = try Census.Sweep.Record.newest(kind: kind.rawValue, count: newest).fetch.all(connection)
                own += try Census.Sweep.Record.ids(kind: kind.rawValue, from: from, to: to).fetch.all(connection)
                var seen = Swift.Set(try Census.Result.Record.repositories(in: own).fetch.all(connection))
                var superseded: [Swift.Int: [Swift.String]] = [:]
                for row in try Census.Result.Swept.of(kind: kind.rawValue, outside: own).fetch.all(connection) where !seen.insert(row.repository).inserted {
                    superseded[row.sweep, default: []].append(row.repository)
                }
                for (sweep, repositories) in superseded.sorted(by: { $0.key < $1.key }) {
                    try Census.Result.Record.removal(of: sweep, repositories: repositories).execute(connection)
                }
                kept += own
            }
            try Census.Sweep.Job.Record.removal(outside: kept).execute(connection)
            try Census.Lint.Total.Record.removal(outside: kept).execute(connection)
        }
    }
#endif
