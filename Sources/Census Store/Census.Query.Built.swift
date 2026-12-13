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
            let sweeps = try Census.Sweep.Record.of(kind: kind.rawValue).fetch.all(connection)
                .compactMap(Census.Sweep.Held.init)
                .sorted { $0.id.underlying > $1.id.underlying }
                .prefix(Swift.Int(clamping: limit))
            var built: [Census.Sweep.Built] = []
            for sweep in sweeps {
                let rows = try Census.Result.Record.of(sweep: sweep.id).fetch.all(connection)
                built.append(.init(sweep: sweep, results: rows.compactMap { Census.Result($0, of: sweep) }))
            }
            return built
        }
    }
#endif
