#if Store
    public import Cardinal
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Census_Rules
    import Census_SQL

    extension Census.Query {
        public struct Conforming: Sendable {
            public let conformances: Census.Conformances

            public init(_ conformances: Census.Conformances) {
                self.conformances = conformances
            }
        }
    }

    extension Census.Query.Conforming: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Cardinal {
            let held = Census.Conformances.Record(conformances)
            let repository = held.repository
            let later = try Census.Conformances.Record.later(than: held.at, of: repository).fetch.count(connection)
            guard later == 0 else { return 0 }
            try Census.Conformances.Record.removal(of: repository).execute(connection)
            try Census.Conformances.Answer.Record.removal(of: repository).execute(connection)
            try Census.Conformances.Record.insertion([held]).execute(connection)
            let rows = conformances.answers.enumerated().map {
                Census.Conformances.Answer.Record($0.element, of: conformances.repository, at: Cardinal(Swift.UInt($0.offset)))
            }
            try Census.Query.Inserting(rows).run(connection)
            return Cardinal(Swift.UInt(rows.count))
        }
    }
#endif
