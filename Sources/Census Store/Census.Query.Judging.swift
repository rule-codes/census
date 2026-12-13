#if Store
    public import Cardinal
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Time
    public import Census_Rules
    import Census_SQL

    extension Census.Query {
        public struct Judging: Sendable {
            public let verdicts: [Census.Verdict]
            public let at: Time.Instant

            public init(_ verdicts: [Census.Verdict], at: Time.Instant) {
                self.verdicts = verdicts
                self.at = at
            }
        }
    }

    extension Census.Query.Judging: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Cardinal {
            for verdict in verdicts {
                try Census.Query.Proceeding().run(connection)
                try Census.Verdict.Record.removal(of: verdict).execute(connection)
            }
            try Census.Query.Storing(verdicts.map { Census.Verdict.Record($0, at: at) }).run(connection)
            return Cardinal(Swift.UInt(verdicts.count))
        }
    }
#endif
