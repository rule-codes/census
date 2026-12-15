#if Store
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Census_Rules
    import Census_SQL

    extension Census.Query {
        public struct Unsettling: Sendable {
            public init() {}
        }
    }

    extension Census.Query.Unsettling: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            try Census.Query.Proceeding().run(connection)
            guard let run = try Census.Query.Latest().run(connection) else { return }
            try Census.Run.Unsettled.removal(of: run).execute(connection)
            try Census.Run.Unsettled.insertion([Census.Run.Unsettled(run: run)]).execute(connection)
        }
    }
#endif
