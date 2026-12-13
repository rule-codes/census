#if Store
    public import Cardinal
    public import Census
    public import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Census_Rules

    extension Census.Query {
        public struct Requesting: Sendable {
            public let rows: [Census.Check.Request.Record]

            public init(_ rows: [Census.Check.Request.Record]) {
                self.rows = rows
            }
        }
    }

    extension Census.Query.Requesting: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Cardinal {
            let held = Swift.Set(try Census.Check.Request.Record.fetch.all(connection).map { "\($0.repository)\u{0}\($0.head)\u{0}\($0.kind)" })
            var seen = held
            let new = rows.filter { seen.insert("\($0.repository)\u{0}\($0.head)\u{0}\($0.kind)").inserted }
            try Census.Query.Storing(new).run(connection)
            return Cardinal(Swift.UInt(new.count))
        }
    }
#endif
