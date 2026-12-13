#if Store
    public import Tagged
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Days: Sendable {
            public let repository: Census.Repository.ID
            public let kind: Census.Check.Kind?

            public init(repository: Census.Repository.ID, kind: Census.Check.Kind?) {
                self.repository = repository
                self.kind = kind
            }
        }
    }

    extension Census.Query.Days: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Result.Day] {
            try Census.Result.Day.Record.of(repository: repository.underlying.lowercased())
                .fetch.all(connection)
                .compactMap(Census.Result.Day.init)
                .filter { kind == nil || $0.kind == kind }
                .sorted { $0.day != $1.day ? $0.day > $1.day : $0.kind.rawValue < $1.kind.rawValue }
        }
    }
#endif
