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
            let rows = try Census.Result.Record.of(repository: repository.underlying.lowercased()).fetch.all(connection)
            var sweeps: [Swift.Int: Census.Sweep.Held] = [:]
            for id in Swift.Set(rows.map(\.sweep)) {
                if let row = try Census.Sweep.Record.of(Census.Sweep.ID(id)).fetch.one(connection), let held = Census.Sweep.Held(row) {
                    sweeps[id] = held
                }
            }
            let newest =
                rows
                .compactMap { row in sweeps[row.sweep].flatMap { Census.Result(row, of: $0) } }
                .filter { kind == nil || $0.kind == kind }
                .sorted { $0.at.seconds != $1.at.seconds ? $0.at.seconds > $1.at.seconds : $0.kind.rawValue < $1.kind.rawValue }
            guard let limit else { return newest }
            var taken: [Census.Check.Kind: Swift.Int] = [:]
            return newest.filter { result in
                taken[result.kind, default: 0] += 1
                return taken[result.kind, default: 0] <= Swift.Int(clamping: limit)
            }
        }
    }
#endif
