#if Store
    public import Cardinal
    import Tagged
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Parting: Sendable {
            public let sweep: Census.Sweep
            public let id: Census.Sweep.ID?

            public init(_ sweep: Census.Sweep, results id: Census.Sweep.ID?) {
                self.sweep = sweep
                self.id = id
            }
        }
    }

    extension Census.Query.Parting: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Sweep.Recorded {
            var checks: [Swift.String: Census.Check.Record] = [:]
            var order: [Swift.String] = []
            for check in sweep.checks.map(Census.Check.Record.init) {
                let key = "\(check.repository)\u{0}\(check.head)\u{0}\(check.kind)"
                if checks.updateValue(check, forKey: key) == nil { order.append(key) }
            }
            var lint: [Swift.String: Census.Lint.Record] = [:]
            var counted: [Swift.String] = []
            for count in sweep.lint.map(Census.Lint.Record.init) {
                let key = "\(count.repository)\u{0}\(count.head)\u{0}\(count.tool)"
                if lint.updateValue(count, forKey: key) == nil { counted.append(key) }
            }
            let checked = try Census.Query.Checking(order.compactMap { checks[$0] }).run(connection)
            let linted = try Census.Query.Linting(counted.compactMap { lint[$0] }).run(connection)
            try Census.Query.Ruling(sweep).run(connection)
            try Census.Query.Allocating(sweep).run(connection)
            try Census.Query.Hopping(sweep).run(connection)
            try Census.Query.Hiding(sweep).run(connection)
            try Census.Query.Loosening(sweep).run(connection)
            if let id, !sweep.results.isEmpty {
                var held: [Swift.String: Census.Result.Record] = [:]
                for result in sweep.results.map({ Census.Result.Record($0, sweep: id) }) { held[result.repository] = result }
                let rows = Swift.Array(held.values)
                try SQL::SQL.Batch.forEach(rows) { chunk throws(ISO.`9075`.Error) in
                    try Census.Result.Record.upsertion(Swift.Array(chunk)).execute(connection)
                }
            }
            return .init(checks: checked, lint: linted)
        }
    }
#endif
