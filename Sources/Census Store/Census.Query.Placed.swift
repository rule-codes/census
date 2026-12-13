#if Store
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Census_Rules
    import Census_SQL
    import Time

    extension Census.Query {
        public struct Placed: Sendable {
            public init() {}
        }
    }

    extension Census.Query.Placed: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Swift.Int64? {
            try Census.Placement.Record.latest.fetch.one(connection).flatMap { $0 }.map(\.seconds)
        }
    }
#endif
