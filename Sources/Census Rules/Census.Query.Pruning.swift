#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Pruning: Sendable {
            public let oldest: Census.Run.ID

            public init(before oldest: Census.Run.ID) {
                self.oldest = oldest
            }
        }
    }

    extension Census.Query.Pruning: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Swift.Void {
            try Census.Catalogue.Record.removal(before: oldest).execute(connection)
            try Census.Finding.Stored.removal(before: oldest).execute(connection)
            try Census.Run.Derived.removal(before: oldest).execute(connection)
        }
    }
#endif
