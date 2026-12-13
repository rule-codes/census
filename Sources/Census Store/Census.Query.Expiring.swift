#if Store
    import Tagged
    public import Time
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Expiring: Sendable {
            public let newest: Time.Instant
            public let results: Swift.Int64
            public let summaries: Swift.Int64

            public init(before newest: Time.Instant, results: Swift.Int64, summaries: Swift.Int64) {
                self.newest = newest
                self.results = results
                self.summaries = summaries
            }
        }
    }

    extension Census.Query.Expiring: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            let results = Time.Instant(secondsSinceUnixEpoch: newest.seconds - self.results * 86_400)
            let summaries = Time.Instant(secondsSinceUnixEpoch: newest.seconds - self.summaries * 86_400)
            try Census.Result.Record.removal(before: results).execute(connection)
            try Census.Sweep.Job.Record.removal(before: summaries).execute(connection)
            try Census.Result.Day.Record.removal(before: Census.Result.Day.day(summaries.seconds)).execute(connection)
        }
    }
#endif
