#if Store
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Unlinting: Sendable {
            public let repositories: [Swift.String]

            public init(_ repositories: [Swift.String]) {
                self.repositories = repositories
            }
        }
    }

    extension Census.Query.Unlinting: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            try SQL::SQL.Batch.forEach(repositories) { chunk throws(ISO.`9075`.Error) in
                try Census.Query.Proceeding().run(connection)
                try Census.Lint.Record.removal(of: Swift.Array(chunk)).execute(connection)
                try Census.Lint.Count.Record.removal(of: Swift.Array(chunk)).execute(connection)
            }
        }
    }
#endif
