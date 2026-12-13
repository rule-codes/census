#if Store
    public import Cardinal
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Interfacing: Sendable {
            public let interface: Census.Interface

            public init(_ interface: Census.Interface) {
                self.interface = interface
            }
        }
    }

    extension Census.Query.Interfacing: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Cardinal {
            let held = Census.Interface.Record(interface)
            let later = try Census.Interface.Record.later(than: held).fetch.count(connection)
            guard later == 0 else { return 0 }
            try Census.Interface.Record.removal(of: held.repository).execute(connection)
            try Census.Interface.Symbol.Record.removal(of: held.repository).execute(connection)
            try Census.Interface.Record.insertion([held]).execute(connection)
            let rows = interface.symbols.enumerated().map {
                Census.Interface.Symbol.Record($0.element, of: interface.repository, at: Cardinal(Swift.UInt($0.offset)))
            }
            try Census.Query.Inserting(rows).run(connection)
            return Cardinal(Swift.UInt(rows.count))
        }
    }
#endif
