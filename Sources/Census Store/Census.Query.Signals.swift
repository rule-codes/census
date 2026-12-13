#if Store
    public import Tagged
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Signals: Sendable {
            public let repository: Census.Repository.ID?

            public init(repository: Census.Repository.ID?) {
                self.repository = repository
            }
        }
    }

    extension Census.Query.Signals: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Signal.Found] {
            let rows: [Census.Signal.Record] =
                if let repository {
                    try Census.Signal.Record.of(repository: repository.underlying.lowercased()).fetch.all(connection)
                } else {
                    try Census.Signal.Record.fetch.all(connection)
                }
            let place = Swift.Dictionary(uniqueKeysWithValues: Census.Signal.allCases.enumerated().map { ($1, $0) })
            return rows.compactMap(Census.Signal.Found.init).sorted { first, second in
                if first.repository != second.repository { return first.repository.underlying < second.repository.underlying }
                if first.kind != second.kind { return first.kind.rawValue < second.kind.rawValue }
                return (place[first.signal] ?? 0) < (place[second.signal] ?? 0)
            }
        }
    }
#endif
