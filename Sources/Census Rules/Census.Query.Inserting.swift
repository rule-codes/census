#if Rules
    public import ISO_9075_Call_Level_Interface
    public import Census
    import Census_SQL
    public import SQL

    extension Census.Query {
        public struct Inserting<Row: SQL::SQL.Table & Sendable>: Sendable where Row.QueryOutput == Row {
            public let rows: [Row]

            public init(_ rows: [Row]) {
                self.rows = rows
            }
        }
    }

    extension Census.Query.Inserting: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            try SQL::SQL.Batch.forEach(rows) { chunk throws(ISO.`9075`.Error) in
                try Row.insertion(Swift.Array(chunk)).execute(connection)
            }
        }
    }
#endif
