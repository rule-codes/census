#if Store
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged
    public import Census_Rules
    import Census_SQL
    import Git

    extension Census.Query {
        public struct Unused: Sendable {
            public let repository: Census.Repository.ID

            public init(repository: Census.Repository.ID) {
                self.repository = repository
            }
        }
    }

    extension Census.Query.Unused: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Unused? {
            let key = repository.underlying.lowercased()
            let rows = try Census.Unused.Record.of(key).fetch.all(connection)
            guard let held = rows.first, let head = Git.Object.ID(rawValue: held.head) else { return nil }
            let symbols = try Census.Unused.Symbol.Record.ordered(of: key)
                .fetch.all(connection)
                .map(Census.Unused.Symbol.init)
            return Census.Unused(
                repository: repository,
                head: head,
                platform: held.platform,
                run: held.run,
                at: held.at,
                dependents: held.dependents.isEmpty ? [] : held.dependents.split(separator: "\n").map(Swift.String.init),
                symbols: symbols
            )
        }
    }
#endif
