#if Store
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Census_Rules
    import Census_SQL
    import Time

    extension Census.Query {
        public struct Hiding: Sendable {
            public let sweep: Census.Sweep

            public init(_ sweep: Census.Sweep) {
                self.sweep = sweep
            }
        }
    }

    extension Census.Query.Hiding: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            var named = Swift.Set(sweep.gates.filter { $0.kind == .hidden }.map { $0.repository.underlying.lowercased() })
            named.formUnion(sweep.hidden.map { $0.repository.underlying.lowercased() })
            guard !named.isEmpty else { return }
            let repositories = Swift.Array(named).sorted()
            try Census.Query.Proceeding().run(connection)
            var later = Swift.Set(try Census.Hidden.Count.Record.later(than: sweep.at, in: repositories).fetch.all(connection))
            later.formUnion(try Census.Check.Record.later(than: sweep.at, kind: .hidden, in: repositories).fetch.all(connection))
            let fresh = repositories.filter { !later.contains($0) }
            guard !fresh.isEmpty else { return }
            let kept = Swift.Set(fresh)
            try Census.Hidden.Count.Record.removal(of: fresh).execute(connection)
            try Census.Hidden.Entry.Record.removal(of: fresh).execute(connection)
            try Census.Query.Storing(
                sweep.hidden.filter { kept.contains($0.repository.underlying.lowercased()) }.map(Census.Hidden.Count.Record.init)
            )
            .run(connection)
            try Census.Query.Storing(
                sweep.entries.filter { kept.contains($0.repository.underlying.lowercased()) }.map(Census.Hidden.Entry.Record.init)
            )
            .run(connection)
        }
    }
#endif
