#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Deriving: Sendable {
            public let run: Census.Run.ID

            public init(run: Census.Run.ID) {
                self.run = run
            }
        }
    }

    extension Census.Query.Deriving: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Swift.Void {
            let graph = try Census.Query.Graph(of: run).run(connection)
            let catalogue = try Census.Query.Catalogue(of: run, graph: graph).run(connection)
            let findings = try Census.Query.Findings(of: Census.Rule.allCases, in: run, graph: graph).run(connection)
            try Census.Catalogue.Record.removal(of: run).execute(connection)
            try Census.Finding.Stored.removal(of: run).execute(connection)
            try Census.Run.Derived.removal(of: run).execute(connection)
            var seen: Swift.Set<Swift.String> = []
            let unique = catalogue.entries.filter { seen.insert($0.repository.underlying).inserted }
            try Census.Query.Inserting(unique.map { Census.Catalogue.Record($0, run: run) }).run(connection)
            try Census.Query.Inserting(findings.map { Census.Finding.Stored($0, run: run) }).run(connection)
            try Census.Run.Derived.insertion([Census.Run.Derived(run: run)]).execute(connection)
        }
    }
#endif
