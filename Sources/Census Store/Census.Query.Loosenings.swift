#if Store
    public import Cardinal
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    import Tagged

    extension Census.Query {
        public struct Loosenings: Sendable {
            public let repository: Census.Repository.ID?
            public let limit: Cardinal

            public init(repository: Census.Repository.ID?, limit: Cardinal) {
                self.repository = repository
                self.limit = limit
            }
        }
    }

    extension Census.Query.Loosenings: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Loosening] {
            try Census.Loosening.Record.newest(of: repository?.underlying.lowercased())
                .limit(Swift.Int(clamping: limit))
                .fetch.all(connection)
                .compactMap(Census.Loosening.init)
        }
    }
#endif
