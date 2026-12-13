#if Store
    public import Tagged
    public import Census
    public import Census_Rules
    import Git
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Interface: Sendable {
            public let repository: Census.Repository.ID

            public init(repository: Census.Repository.ID) {
                self.repository = repository
            }
        }
    }

    extension Census.Query.Interface: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Interface? {
            let key = repository.underlying.lowercased()
            let rows = try Census.Interface.Record.of(key).fetch.all(connection)
            guard let held = rows.first, let head = Git.Object.ID(rawValue: held.head) else { return nil }
            let symbols = try Census.Interface.Symbol.Record.of(key)
                .fetch.all(connection)
                .map(Census.Interface.Symbol.init)
            return Census.Interface(repository: repository, head: head, platform: held.platform, run: held.run, at: held.at, symbols: symbols)
        }
    }
#endif
