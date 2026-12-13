#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Roles: Sendable {
            public let run: Census.Run.ID

            public init(of run: Census.Run.ID) {
                self.run = run
            }
        }
    }

    extension Census.Query.Roles: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Role] {
            let holders = try Census.Role.statement(of: run).fetch.all(connection).compactMap(Census.Role.init)
            let others = try Census.Role.Other.statement(of: run).fetch.all(connection).compactMap { record in
                Census.Role.Other(record).map { (holder: Census.Repository.ID(record.holder), other: $0) }
            }
            return Census.Role.assembled(holders, others: others)
        }
    }
#endif
