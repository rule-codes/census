#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Shown: Sendable {
            public let asked: Census.Run.ID?

            public init(or asked: Census.Run.ID? = nil) {
                self.asked = asked
            }
        }
    }

    extension Census.Query.Shown: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Run.ID? {
            if let asked { return asked }
            if let derived = try Census.Run.Derived.latest.fetch.one(connection).flatMap({ $0 }) { return Census.Run.ID(derived) }
            return try Census.Query.Latest().run(connection)
        }
    }
#endif
