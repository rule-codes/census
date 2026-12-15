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
            var kinds: [Swift.String: [Census.Sweep.Record]] = [:]
            for record in try Census.Sweep.Record.fetch.all(connection) {
                kinds[record.kind, default: []].append(record)
            }
            let newest = Swift.Int(clamping: sweeps)
            var kept: [Swift.Int] = []
            for records in kinds.values {
                let ordered = records.sorted { $0.at.seconds != $1.at.seconds ? $0.at.seconds > $1.at.seconds : $0.id > $1.id }
                guard let first = ordered.first else { continue }
                let day = Census.Result.Day.day(first.at.seconds)
                var seen: Swift.Set<Swift.String> = []
                for (index, record) in ordered.enumerated() {
                    let rows = try Census.Result.Record.of(sweep: Census.Sweep.ID(record.id)).fetch.all(connection)
                    if index < newest || Census.Result.Day.day(record.at.seconds) == day {
                        kept.append(record.id)
                        for row in rows { seen.insert(row.repository) }
                        continue
                    }
                    let latest = rows.map(\.repository).filter { seen.insert($0).inserted }
                    if latest.count < rows.count {
                        try Census.Result.Record.removal(of: Census.Sweep.ID(record.id), keeping: latest).execute(connection)
                    }
                }
            }
            try Census.Sweep.Job.Record.removal(outside: kept).execute(connection)
            try Census.Lint.Total.Record.removal(outside: kept).execute(connection)
        }
    }
#endif
