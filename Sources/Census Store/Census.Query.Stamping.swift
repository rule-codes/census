#if Store
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Stamping: Sendable {
            public let first: Census.Revision.ID

            public init(from first: Census.Revision.ID) {
                self.first = first
            }
        }
    }

    extension Census.Query.Stamping: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            try Census.Query.Proceeding().run(connection)
            try Census.Revision.Record.stamping(from: first).execute(connection)
        }
    }
#endif
