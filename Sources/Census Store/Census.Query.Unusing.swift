#if Store
    public import Cardinal
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Census_Rules
    import Census_SQL

    extension Census.Query {
        public struct Unusing: Sendable {
            public let unused: Census.Unused

            public init(_ unused: Census.Unused) {
                self.unused = unused
            }
        }
    }

    extension Census.Query.Unusing: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Cardinal {
            let held = Census.Unused.Record(unused)
            let repository = held.repository
            let later = try Census.Unused.Record.later(than: held.at, of: repository).fetch.count(connection)
            guard later == 0 else { return 0 }
            try Census.Unused.Record.removal(of: repository).execute(connection)
            try Census.Unused.Symbol.Record.removal(of: repository).execute(connection)
            try Census.Unused.Record.insertion([held]).execute(connection)
            let rows = unused.symbols.enumerated().map {
                Census.Unused.Symbol.Record($0.element, of: unused.repository, at: Cardinal(Swift.UInt($0.offset)))
            }
            try Census.Query.Inserting(rows).run(connection)
            return Cardinal(Swift.UInt(rows.count))
        }
    }
#endif
