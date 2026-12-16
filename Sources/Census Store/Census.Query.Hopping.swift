#if Store
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Census_Rules
    import Census_SQL
    import Time

    extension Census.Query {
        public struct Hopping: Sendable {
            public let sweep: Census.Sweep

            public init(_ sweep: Census.Sweep) {
                self.sweep = sweep
            }
        }
    }

    extension Census.Query.Hopping: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            var named = Swift.Set(sweep.gates.filter { $0.kind == .hops }.map { $0.repository.underlying.lowercased() })
            named.formUnion(sweep.hops.map { $0.repository.underlying.lowercased() })
            guard !named.isEmpty else { return }
            let repositories = Swift.Array(named).sorted()
            try Census.Query.Proceeding().run(connection)
            var later = Swift.Set(try Census.Hop.Count.Record.later(than: sweep.at, in: repositories).fetch.all(connection))
            later.formUnion(try Census.Check.Record.later(than: sweep.at, kind: .hops, in: repositories).fetch.all(connection))
            let fresh = repositories.filter { !later.contains($0) }
            guard !fresh.isEmpty else { return }
            let kept = Swift.Set(fresh)
            try Census.Hop.Count.Record.removal(of: fresh).execute(connection)
            try Census.Query.Storing(
                sweep.hops.filter { kept.contains($0.repository.underlying.lowercased()) }.map(Census.Hop.Count.Record.init)
            )
            .run(connection)
        }
    }
#endif
