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
            let listed = Census.Sweep.Record.listed(kind: kind?.rawValue, sweep: sweep?.underlying, limit: limit)
            let records = try listed.fetch.all(connection)
            let sums = try Census.Sweep.Job.Record.spent(sweeps: listed.select { $0.id }).fetch.all(connection)
            let spent = Dictionary(uniqueKeysWithValues: sums.map { ($0.0, (jobs: $0.1, ran: $0.2, waited: $0.3)) })
            let held = records.compactMap { Census.Sweep.Held($0, spent: spent) }
            guard let sweep, let one = held.first else { return held }
            let jobs = try Census.Sweep.Job.Record.of(sweep: sweep).fetch.all(connection)
            let totals = try Census.Lint.Total.Record.ordered(sweep: sweep).fetch.all(connection)
            return [one.with(jobs: jobs.map(Census.Sweep.Job.init), totals: totals.compactMap(Census.Lint.Total.init))]
        }
    }
#endif
