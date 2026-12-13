#if Store
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged
    import Cardinal
    public import Census_Rules
    import Census_SQL
    import Git

    extension Census.Query {
        public struct Conformances: Sendable {
            public let repository: Census.Repository.ID

            public init(repository: Census.Repository.ID) {
                self.repository = repository
            }
        }
    }

    extension Census.Query.Conformances: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Conformances? {
            let key = repository.underlying.lowercased()
            let rows = try Census.Conformances.Record.of(key).fetch.all(connection)
            guard let held = rows.first, let head = Git.Object.ID(rawValue: held.head),
                let state = Census.Check.State(rawValue: held.state)
            else { return nil }
            let answers = try Census.Conformances.Answer.Record.ordered(of: key)
                .fetch.all(connection)
                .map(Census.Conformances.Answer.init)
            return Census.Conformances(
                repository: repository,
                head: head,
                platform: held.platform,
                run: held.run,
                at: held.at,
                state: state,
                types: Cardinal(Swift.UInt(Swift.max(0, held.types))),
                answers: answers
            )
        }
    }
#endif
