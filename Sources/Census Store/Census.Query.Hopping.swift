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
            var repositories = Swift.Set(sweep.gates.filter { $0.kind == .hops }.map { $0.repository.underlying.lowercased() })
            repositories.formUnion(sweep.hops.map { $0.repository.underlying.lowercased() })
            let hopsOf = Swift.Dictionary(grouping: sweep.hops) { $0.repository.underlying.lowercased() }
            for repository in repositories.sorted() {
                try Census.Query.Proceeding().run(connection)
                let counted = try Census.Hop.Count.Record.latest(of: repository).fetch.one(connection).flatMap { $0 }
                let checked = try Census.Check.Record.latest(of: repository, kind: .hops).fetch.one(connection).flatMap { $0 }
                let latest = [counted, checked].compactMap { $0 }.map(\.seconds).max()
                if let latest, latest > sweep.at.seconds { continue }
                try Census.Hop.Count.Record.removal(of: repository).execute(connection)
                try Census.Query.Storing(
                    (hopsOf[repository] ?? []).map(Census.Hop.Count.Record.init)
                )
                .run(connection)
            }
        }
    }
#endif
