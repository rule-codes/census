#if Store
    public import Cardinal
    import Tagged
    import Time
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Sweeping: Sendable {
            public let sweep: Census.Sweep
            public let sweeps: Cardinal
            public let summaries: Swift.Int64

            public init(_ sweep: Census.Sweep, sweeps: Cardinal, summaries: Swift.Int64) {
                self.sweep = sweep
                self.sweeps = sweeps
                self.summaries = summaries
            }
        }
    }

    extension Census.Query.Sweeping: SQL::SQL.Transaction {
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
            let recorded = { (results: Swift.Int) in
                Census.Sweep.Recorded(checks: checked, lint: linted, results: Cardinal(Swift.UInt(results)))
            }

            if try Census.Sweep.Record.of(run: sweep.run).fetch.count(connection) > 0 { return recorded(0) }
            let last = try Census.Sweep.Record.last.fetch.one(connection).flatMap { $0 }
            let id = Census.Sweep.ID((last ?? 0) + 1)
            try Census.Sweep.Record.insertion([Census.Sweep.Record(sweep, id: id)]).execute(connection)
            let newest = try Census.Sweep.Record.newest.fetch.one(connection).flatMap { $0 } ?? sweep.at
            let day = Census.Result.Day.day(sweep.at.seconds)
            let latest = try Census.Sweep.Record.of(kind: sweep.kind.rawValue).fetch.all(connection).map(\.at.seconds).max() ?? sweep.at.seconds
            if sweep.at.seconds >= newest.seconds - summaries * 86_400 {
                try Census.Query.Storing(sweep.jobs.map { Census.Sweep.Job.Record($0, sweep: id) }).run(connection)
                var held: [Swift.String: Census.Result.Record] = [:]
                for result in sweep.results.map({ Census.Result.Record($0, sweep: id) }) { held[result.repository] = result }
                try Census.Query.Storing(Swift.Array(held.values)).run(connection)
                if day == Census.Result.Day.day(latest) { try Census.Query.Summarizing(sweep.kind, day: day).run(connection) }
            }
            if !sweep.lint.isEmpty {
                let totals = Census.Lint.Total.of(try Census.Lint.Count.Record.fetch.all(connection).compactMap(Census.Lint.Count.init))
                try Census.Query.Storing(totals.map { Census.Lint.Total.Record($0, sweep: id) }).run(connection)
            }
            try Census.Query.Expiring(before: newest, summaries: summaries).run(connection)
            try Census.Query.Retaining(newest: sweeps).run(connection)
            let kept = Swift.Int(clamping: try Census.Result.Record.of(sweep: id).fetch.count(connection))
            if kept > 0 { try Census.Query.Signalling(sweep.kind).run(connection) }
            return recorded(kept)
        }
    }
#endif
