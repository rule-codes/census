#if Store
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Census_Rules
    import Census_SQL
    import Time

    extension Census.Query {
        public struct Allocating: Sendable {
            public let sweep: Census.Sweep

            public init(_ sweep: Census.Sweep) {
                self.sweep = sweep
            }
        }
    }

    extension Census.Query.Allocating: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            var repositories = Swift.Set(sweep.gates.filter { $0.kind == .allocations }.map { $0.repository.underlying.lowercased() })
            repositories.formUnion(sweep.counts.map { $0.repository.underlying.lowercased() })
            repositories.formUnion(sweep.uncounted.map { $0.repository.underlying.lowercased() })
            let countsOf = Swift.Dictionary(grouping: sweep.counts) { $0.repository.underlying.lowercased() }
            let uncountedOf = Swift.Dictionary(grouping: sweep.uncounted) { $0.repository.underlying.lowercased() }
            for repository in repositories.sorted() {
                try Census.Query.Proceeding().run(connection)
                let counted = try Census.Allocation.Count.Record.latest(of: repository).fetch.one(connection).flatMap { $0 }
                let uncounted = try Census.Allocation.Uncounted.Record.latest(of: repository).fetch.one(connection).flatMap { $0 }
                let checked = try Census.Check.Record.latest(of: repository, kind: .allocations).fetch.one(connection).flatMap { $0 }
                let latest = [counted, uncounted, checked].compactMap { $0 }.map(\.seconds).max()
                if let latest, latest > sweep.at.seconds { continue }
                try Census.Allocation.Count.Record.removal(of: repository).execute(connection)
                try Census.Allocation.Uncounted.Record.removal(of: repository).execute(connection)
                try Census.Query.Storing(
                    (countsOf[repository] ?? []).map(Census.Allocation.Count.Record.init)
                )
                .run(connection)
                try Census.Query.Storing(
                    (uncountedOf[repository] ?? []).map(Census.Allocation.Uncounted.Record.init)
                )
                .run(connection)
            }
        }
    }
#endif
