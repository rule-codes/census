#if Store
    import Tagged
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Ruling: Sendable {
            public let sweep: Census.Sweep

            public init(_ sweep: Census.Sweep) {
                self.sweep = sweep
            }
        }
    }

    extension Census.Query.Ruling: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            guard !sweep.lint.isEmpty else { return }
            let named = Swift.Array(Swift.Set(sweep.lint.map { $0.repository.underlying.lowercased() }))
            var replaced: Swift.Set<Swift.String> = []
            for (repository, tool) in try Census.Lint.Record.replaced(in: named, run: sweep.run, at: sweep.at).fetch.all(connection) {
                replaced.insert("\(repository)\u{0}\(tool)")
            }
            for tool in Census.Lint.Tool.allCases {
                let repositories = sweep.lint
                    .filter { $0.tool == tool }
                    .map { $0.repository.underlying.lowercased() }
                    .filter { replaced.contains("\($0)\u{0}\(tool.rawValue)") }
                try SQL::SQL.Batch.forEach(repositories) { chunk throws(ISO.`9075`.Error) in
                    try Census.Lint.Count.Record.removal(tool: tool.rawValue, repositories: Swift.Array(chunk)).execute(connection)
                }
            }
            var counts: [Swift.String: Census.Lint.Count.Record] = [:]
            for count in sweep.rules.map(Census.Lint.Count.Record.init) where replaced.contains("\(count.repository)\u{0}\(count.tool)") {
                counts["\(count.repository)\u{0}\(count.tool)\u{0}\(count.rule)\u{0}\(count.severity)"] = count
            }
            try Census.Query.Storing(Swift.Array(counts.values)).run(connection)
        }
    }
#endif
