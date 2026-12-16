#if Store
    public import Cardinal
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Census_Rules
    import Census_SQL
    import Tagged

    extension Census.Query {
        public struct Built: Sendable {
            public let kind: Census.Check.Kind
            public let limit: Cardinal

            public init(kind: Census.Check.Kind, limit: Cardinal = 60) {
                self.kind = kind
                self.limit = limit
            }
        }
    }

    extension Census.Query.Built: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Sweep.Built] {
            let count = Swift.Int(clamping: limit)
            let sweeps = try Census.Sweep.Record.last(kind: kind.rawValue, count: count).fetch.all(connection)
            var states: [Swift.Int: [Census.Sweep.Built.State]] = [:]
            for (sweep, repository, head, state) in try Census.Result.Record.states(of: Census.Sweep.Record.lastIDs(kind: kind.rawValue, count: count)).fetch.all(connection) {
                guard let state = Census.Check.State(rawValue: state) else { continue }
                states[sweep, default: []].append(.init(repository: .init(repository), head: head, state: state))
            }
            return sweeps.map { id, run, started, at in
                .init(id: Census.Sweep.ID(id), run: run, started: started, at: at, states: states[id] ?? [])
            }
        }
    }
#endif
