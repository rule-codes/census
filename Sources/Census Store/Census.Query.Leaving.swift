#if Store
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Leaving: Sendable {
            public let run: Census.Run.ID
            public let repositories: [Swift.String]

            public init(_ run: Census.Run.ID, repositories: [Swift.String]) {
                self.run = run
                self.repositories = repositories
            }
        }
    }

    extension Census.Query.Leaving: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            let names = Swift.Array(Swift.Set(repositories.map { $0.lowercased() }))
            try SQL::SQL.Batch.forEach(names) { chunk throws(ISO.`9075`.Error) in
                try Census.Query.Proceeding().run(connection)
                try Census.Run.Member.removal(of: run, repositories: Swift.Array(chunk)).execute(connection)
            }
        }
    }
#endif
