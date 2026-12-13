#if Store
    import Time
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

            public init(repository: Census.Repository.ID, kind: Census.Check.Kind?) {
                self.repository = repository
                self.kind = kind
            }
        }
    }

    extension Census.Query.Results: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Result] {
            let rows = try Census.Result.Record.of(repository: repository.underlying.lowercased()).fetch.all(connection)
            var sweeps: [Swift.Int: Census.Sweep.Held] = [:]
            for id in Swift.Set(rows.map(\.sweep)) {
                if let row = try Census.Sweep.Record.of(Census.Sweep.ID(id)).fetch.one(connection), let held = Census.Sweep.Held(row) {
                    sweeps[id] = held
                }
            }
            return
                rows
                .compactMap { row in sweeps[row.sweep].flatMap { Census.Result(row, of: $0) } }
                .filter { kind == nil || $0.kind == kind }
                .sorted { $0.at.seconds != $1.at.seconds ? $0.at.seconds > $1.at.seconds : $0.kind.rawValue < $1.kind.rawValue }
        }
    }
#endif
