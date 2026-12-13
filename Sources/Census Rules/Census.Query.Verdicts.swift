#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Verdicts: Sendable {
            public init() {}
        }
    }

    extension Census.Query.Verdicts: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Verdict] {
            try Census.Verdict.Record.fetch.all(connection).compactMap(Census.Verdict.init)
        }
    }
#endif
