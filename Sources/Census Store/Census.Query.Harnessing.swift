#if Store
    public import Cardinal
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Harnessing: Sendable {
            public let harness: Census.Harness

            public init(_ harness: Census.Harness) {
                self.harness = harness
            }
        }
    }

    extension Census.Query.Harnessing: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Cardinal {
            var rows: [Swift.String: Census.Harness.Result.Record] = [:]
            var order: [Swift.String] = []
            for row in harness.results.map(Census.Harness.Result.Record.init) {
                let key = "\(row.repository)\u{0}\(row.tool)"
                if rows.updateValue(row, forKey: key) == nil { order.append(key) }
            }
            let kept = order.compactMap { rows[$0] }
            var written = 0
            try SQL::SQL.Batch.forEach(kept) { chunk throws(ISO.`9075`.Error) in
                written += try Census.Harness.Result.Record.upsertion(Swift.Array(chunk)).fetch.all(connection).count
            }
            return Cardinal(Swift.UInt(written))
        }
    }
#endif
