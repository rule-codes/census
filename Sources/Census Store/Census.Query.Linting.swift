#if Store
    public import Cardinal
    public import Census
    public import Census_Rules
    public import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Linting: Sendable {
            public let rows: [Census.Lint.Record]

            public init(_ rows: [Census.Lint.Record]) {
                self.rows = rows
            }
        }
    }

    extension Census.Query.Linting: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Cardinal {
            var written: Swift.UInt = 0
            try SQL::SQL.Batch.forEach(rows) { chunk throws(ISO.`9075`.Error) in
                written += try Census.Lint.Record.upsertion(Swift.Array(chunk)).fetch.all(connection).count.magnitude
            }
            return Cardinal(written)
        }
    }
#endif
