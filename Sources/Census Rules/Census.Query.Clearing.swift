#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Clearing: Sendable {
            public init() {}
        }
    }

    extension Census.Query.Clearing: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Swift.Void {
            try Census.Catalogue.Record.removal.execute(connection)
            try Census.Finding.Stored.removal.execute(connection)
            try Census.Run.Derived.removal.execute(connection)
        }
    }
#endif
