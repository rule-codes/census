#if Store
    import Tagged
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Signalling: Sendable {
            public let kind: Census.Check.Kind

            public init(_ kind: Census.Check.Kind) {
                self.kind = kind
            }
        }
    }

    extension Census.Query.Signalling: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            let sweeps = try Census.Sweep.Record.of(kind: kind.rawValue)
                .fetch.all(connection)
                .compactMap(Census.Sweep.Held.init)
            var results: [Swift.String: [Census.Result]] = [:]
            for held in sweeps {
                let rows = try Census.Result.Record.of(sweep: held.id).fetch.all(connection)
                for result in rows.compactMap({ Census.Result($0, of: held) }) {
                    results[result.repository.underlying, default: []].append(result)
                }
            }
            try Census.Signal.Record.removal(kind: kind.rawValue).execute(connection)
            try Census.Query.Storing(results.values.flatMap(Census.Signal.found(in:)).map(Census.Signal.Record.init)).run(connection)
        }
    }
#endif
