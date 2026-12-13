#if Store
    public import Cardinal
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Census_Rules
    import Census_SQL

    extension Census.Query {
        public struct Covering: Sendable {
            public let coverage: Census.Coverage

            public init(_ coverage: Census.Coverage) {
                self.coverage = coverage
            }
        }
    }

    extension Census.Query.Covering: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Cardinal {
            let held = Census.Coverage.Record(coverage)
            let repository = held.repository
            let later = try Census.Coverage.Record.later(than: held.at, of: repository).fetch.count(connection)
            guard later == 0 else { return 0 }
            try Census.Coverage.Record.removal(of: repository).execute(connection)
            try Census.Coverage.Function.Record.removal(of: repository).execute(connection)
            try Census.Coverage.Record.insertion([held]).execute(connection)
            let rows = coverage.functions.enumerated().map {
                Census.Coverage.Function.Record($0.element, of: coverage.repository, at: Cardinal(Swift.UInt($0.offset)))
            }
            try Census.Query.Inserting(rows).run(connection)
            return Cardinal(Swift.UInt(rows.count))
        }
    }
#endif
