#if Store
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Newest: Sendable {
            public init() {}
        }
    }

    extension Census.Query.Newest: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Run? {
            guard let latest = try Census.Run.Record.latest.fetch.one(connection).flatMap({ $0 }) else { return nil }
            return try Census.Run.Record.identified(Census.Run.ID(latest)).fetch.one(connection).map(Census.Run.init)
        }
    }
#endif
