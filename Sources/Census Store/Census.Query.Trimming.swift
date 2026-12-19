#if Store
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Cardinal
    import Tagged

    extension Census.Query {
        public struct Trimming: Sendable {
            public let count: Cardinal
            public let revisions: Cardinal

            public init(keeping count: Cardinal, holding revisions: Cardinal) {
                self.count = count
                self.revisions = revisions
            }
        }
    }

    extension Census.Query.Trimming: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            try Census.Query.Proceeding().run(connection)
            var held: [Swift.Int: Swift.Int] = [:]
            for (run, revisions) in try Census.Run.Member.holdings.fetch.all(connection) {
                if let run { held[run] = revisions }
            }
            let runs = try Census.Run.Record.newest.fetch.all(connection)
            var kept = 0
            var holding = 0
            for run in runs {
                let joined = holding + (held[run] ?? 0)
                if kept > 0, kept >= Swift.Int(clamping: count) || joined > Swift.Int(clamping: revisions) { break }
                holding = joined
                kept += 1
            }
            if kept < runs.count {
                let oldest = runs[kept - 1]
                try Census.Query.Proceeding().run(connection)
                try Census.Query.Pruning(before: Census.Run.ID(oldest)).run(connection)
                try Census.Query.Proceeding().run(connection)
                try Census.Run.Member.removal(before: Census.Run.ID(oldest)).execute(connection)
                try Census.Query.Proceeding().run(connection)
                try Census.Run.Record.removal(before: Census.Run.ID(oldest)).execute(connection)
            }
            try Census.Query.Proceeding().run(connection)
            let orphans = try Census.Revision.Record.orphans.fetch.all(connection)
            try SQL::SQL.Batch.forEach(orphans) { chunk throws(ISO.`9075`.Error) in
                let listed = Swift.Array(chunk)
                try Census.Query.Proceeding().run(connection)
                try Census.Package.Record.removal(of: listed).execute(connection)
                try Census.Query.Proceeding().run(connection)
                try Census.Dependency.Record.removal(of: listed).execute(connection)
                try Census.Query.Proceeding().run(connection)
                try Census.Trait.Record.removal(of: listed).execute(connection)
                try Census.Query.Proceeding().run(connection)
                try Census.Product.Record.removal(of: listed).execute(connection)
                try Census.Query.Proceeding().run(connection)
                try Census.Target.Record.removal(of: listed).execute(connection)
                try Census.Query.Proceeding().run(connection)
                try Census.Requirement.Record.removal(of: listed).execute(connection)
                try Census.Query.Proceeding().run(connection)
                try Census.Declaration.Record.removal(of: listed).execute(connection)
                try Census.Query.Proceeding().run(connection)
                try Census.Import.Record.removal(of: listed).execute(connection)
                try Census.Query.Proceeding().run(connection)
                try Census.Lock.Record.removal(of: listed).execute(connection)
                try Census.Query.Proceeding().run(connection)
                try Census.Body.Record.removal(of: listed).execute(connection)
                try Census.Query.Proceeding().run(connection)
                try Census.Failure.Record.removal(of: listed).execute(connection)
                try Census.Query.Proceeding().run(connection)
                try Census.Revision.Record.removal(of: listed).execute(connection)
            }
        }
    }
#endif
