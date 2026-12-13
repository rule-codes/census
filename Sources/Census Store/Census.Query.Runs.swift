#if Store
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Runs: Sendable {
            public init() {}
        }
    }

    extension Census.Query.Runs: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Run] {
            try Census.Run.Record.ordered.fetch.all(connection).map(Census.Run.init)
        }
    }
#endif
