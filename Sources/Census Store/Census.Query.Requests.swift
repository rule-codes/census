#if Store
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Census_Rules
    import Census_SQL
    import Time

    extension Census.Query {
        public struct Requests: Sendable {
            public init() {}
        }
    }

    extension Census.Query.Requests: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Check.Request] {
            try Census.Check.Request.Record.fetch.all(connection).compactMap(Census.Check.Request.init).sorted { $0.at.seconds < $1.at.seconds }
        }
    }
#endif
