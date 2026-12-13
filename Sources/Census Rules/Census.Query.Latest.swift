#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Latest: Sendable {
            public let asked: Census.Run.ID?

            public init(or asked: Census.Run.ID? = nil) {
                self.asked = asked
            }
        }
    }

    extension Census.Query.Latest: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Run.ID? {
            if let asked { return asked }
            return try Census.Run.Record.latest.fetch.one(connection).flatMap { $0 }.map { Census.Run.ID($0) }
        }
    }
#endif
