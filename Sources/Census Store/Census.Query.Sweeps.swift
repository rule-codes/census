#if Store
    public import Cardinal
    public import Tagged
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Sweeps: Sendable {
            public let kind: Census.Check.Kind?
            public let sweep: Census.Sweep.ID?
            public let limit: Cardinal

            public init(kind: Census.Check.Kind?, sweep: Census.Sweep.ID?, limit: Cardinal) {
                self.kind = kind
                self.sweep = sweep
                self.limit = limit
            }
        }
    }

    extension Census.Query.Sweeps: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Sweep.Held] {
            if let sweep {
                guard
                    let row = try Census.Sweep.Record.of(sweep).fetch.one(connection),
                    let held = Census.Sweep.Held(row)
                else { return [] }
                let jobs = try Census.Sweep.Job.Record.of(sweep: sweep).fetch.all(connection)
                let totals = try Census.Lint.Total.Record.of(sweep: sweep).fetch.all(connection)
                return [
                    held.with(
                        jobs: jobs.map(Census.Sweep.Job.init),
                        totals: totals.compactMap(Census.Lint.Total.init).sorted(by: Census.Lint.Total.precedes)
                    )
                ]
            }
            let rows: [Census.Sweep.Record] =
                if let kind {
                    try Census.Sweep.Record.of(kind: kind.rawValue).fetch.all(connection)
                } else {
                    try Census.Sweep.Record.fetch.all(connection)
                }
            return Swift.Array(rows.compactMap(Census.Sweep.Held.init).sorted { $0.id.underlying > $1.id.underlying }.prefix(Swift.Int(clamping: limit)))
        }
    }
#endif
