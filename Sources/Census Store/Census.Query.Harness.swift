#if Store
    public import Tagged
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Harness: Sendable {
            public let repository: Census.Repository.ID?
            public let tool: Swift.String?

            public init(repository: Census.Repository.ID?, tool: Swift.String?) {
                self.repository = repository
                self.tool = tool
            }
        }
    }

    extension Census.Query.Harness: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Harness.Result] {
            try Census.Harness.Result.Record.of(repository: repository?.underlying.lowercased(), tool: tool)
                .fetch.all(connection)
                .compactMap(Census.Harness.Result.init)
        }
    }
#endif
