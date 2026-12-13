#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Settled: Sendable {
            public let run: Census.Run.ID

            public init(of run: Census.Run.ID) {
                self.run = run
            }
        }
    }

    extension Census.Query.Settled: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Settled] {
            Census.Settled.ordered(try Census.Settled.statement(of: run).fetch.all(connection).compactMap(Census.Settled.init))
        }
    }
#endif
