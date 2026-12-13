#if Store
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Proceeding: Sendable {
            public init() {}
        }
    }

    extension Census.Query.Proceeding: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            if Task.isCancelled { throw .transaction("cancelled: the write was given up and is rolled back") }
        }
    }
#endif
