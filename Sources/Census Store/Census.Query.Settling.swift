#if Store
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Census_Rules
    import Census_SQL

    extension Census.Query {
        public struct Settling: Sendable {
            public init() {}
        }
    }

    extension Census.Query.Settling: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Run.ID? {
            guard let run = try Census.Query.Latest().run(connection) else { return nil }
            let unsettled = try Census.Run.Unsettled.of(run).fetch.all(connection).isEmpty == false
            guard try !Census.Query.Derived(run).run(connection) || unsettled else { return nil }
            try Census.Query.Proceeding().run(connection)
            try Census.Query.Deriving(run: run).run(connection)
            try Census.Run.Unsettled.removal(of: run).execute(connection)
            return run
        }
    }
#endif
