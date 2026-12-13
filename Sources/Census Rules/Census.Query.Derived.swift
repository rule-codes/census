#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Derived: Sendable {
            public let run: Census.Run.ID

            public init(_ run: Census.Run.ID) {
                self.run = run
            }
        }
    }

    extension Census.Query.Derived: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Swift.Bool {
            try Census.Run.Derived.of(run).fetch.count(connection) > 0
        }
    }
#endif
