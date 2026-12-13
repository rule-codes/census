#if Store
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Census_Rules
    import Census_SQL

    extension Census.Query {
        public struct Refreshing: Sendable {
            public init() {}
        }
    }

    extension Census.Query.Refreshing: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            try Census.Query.Proceeding().run(connection)
            try Census.Query.Clearing().run(connection)
            if let latest = try Census.Query.Latest().run(connection) {
                try Census.Query.Proceeding().run(connection)
                try Census.Query.Deriving(run: latest).run(connection)
            }
        }
    }
#endif
