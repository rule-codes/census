#if Store
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Loosening: Sendable {
            public let sweep: Census.Sweep

            public init(_ sweep: Census.Sweep) {
                self.sweep = sweep
            }
        }
    }

    extension Census.Query.Loosening: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            var rows: [Swift.String: Census.Loosening.Record] = [:]
            for row in sweep.loosenings.map(Census.Loosening.Record.init) {
                rows["\(row.repository)\u{0}\(row.commit)\u{0}\(row.file)\u{0}\(row.line)\u{0}\(row.kind)"] = row
            }
            try SQL::SQL.Batch.forEach(Swift.Array(rows.values)) { chunk throws(ISO.`9075`.Error) in
                try Census.Query.Proceeding().run(connection)
                try Census.Loosening.Record.upsertion(Swift.Array(chunk)).execute(connection)
            }
        }
    }
#endif
