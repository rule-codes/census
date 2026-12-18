#if Store
    import Time
    public import Cardinal
    public import Tagged
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Results: Sendable {
            public let repository: Census.Repository.ID
            public let kind: Census.Check.Kind?
            public let limit: Cardinal?

            public init(repository: Census.Repository.ID, kind: Census.Check.Kind?, limit: Cardinal? = nil) {
                self.repository = repository
                self.kind = kind
                self.limit = limit
            }
        }
    }

    extension Census.Query.Results: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Result] {
            try Census.Result.Swept.of(repository: repository.underlying.lowercased(), kind: kind?.rawValue, newest: limit)
                .fetch.all(connection)
                .compactMap { Census.Result($0) }
        }
    }
#endif
