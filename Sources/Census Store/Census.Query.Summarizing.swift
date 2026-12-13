#if Store
    public import Tagged
    import Time
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Summarizing: Sendable {
            public let kind: Census.Check.Kind
            public let day: Census.Result.Day.Number

            public init(_ kind: Census.Check.Kind, day: Census.Result.Day.Number) {
                self.kind = kind
                self.day = day
            }
        }
    }

    extension Census.Query.Summarizing: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            let from = Time.Instant(secondsSinceUnixEpoch: Swift.Int64(day.underlying) * 86_400)
            let to = Time.Instant(secondsSinceUnixEpoch: Swift.Int64(day.underlying + 1) * 86_400)
            let sweeps = try Census.Sweep.Record.of(kind: kind.rawValue, from: from, to: to)
                .fetch.all(connection)
                .compactMap(Census.Sweep.Held.init)
            var results: [Swift.String: [Census.Result]] = [:]
            for held in sweeps {
                let rows = try Census.Result.Record.of(sweep: held.id).fetch.all(connection)
                for result in rows.compactMap({ Census.Result($0, of: held) }) {
                    results[result.repository.underlying, default: []].append(result)
                }
            }
            try Census.Result.Day.Record.removal(kind: kind.rawValue, day: day).execute(connection)
            try Census.Query.Storing(results.values.compactMap { Census.Result.Day($0, day: day) }.map(Census.Result.Day.Record.init)).run(connection)
        }
    }
#endif
