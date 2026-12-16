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
            var repositories = Swift.Set(sweep.gates.filter { $0.kind == .hidden }.map { $0.repository.underlying.lowercased() })
            repositories.formUnion(sweep.hidden.map { $0.repository.underlying.lowercased() })
            let hiddenOf = Swift.Dictionary(grouping: sweep.hidden) { $0.repository.underlying.lowercased() }
            let entriesOf = Swift.Dictionary(grouping: sweep.entries) { $0.repository.underlying.lowercased() }
            for repository in repositories.sorted() {
                try Census.Query.Proceeding().run(connection)
                let counted = try Census.Hidden.Count.Record.latest(of: repository).fetch.one(connection).flatMap { $0 }
                let checked = try Census.Check.Record.latest(of: repository, kind: .hidden).fetch.one(connection).flatMap { $0 }
                let latest = [counted, checked].compactMap { $0 }.map(\.seconds).max()
                if let latest, latest > sweep.at.seconds { continue }
                try Census.Hidden.Count.Record.removal(of: repository).execute(connection)
                try Census.Hidden.Entry.Record.removal(of: repository).execute(connection)
                try Census.Query.Storing(
                    (hiddenOf[repository] ?? []).map(Census.Hidden.Count.Record.init)
                )
                .run(connection)
                try Census.Query.Storing(
                    (entriesOf[repository] ?? []).map(Census.Hidden.Entry.Record.init)
                )
                .run(connection)
            }
        }
    }
#endif
