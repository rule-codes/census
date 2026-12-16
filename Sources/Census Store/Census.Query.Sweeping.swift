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
            public let header: Census.Sweep.Header
            public let sweeps: Cardinal
            public let summaries: Swift.Int64
            public let parts: @Sendable (_ each: (Census.Sweep.Part) throws(ISO.`9075`.Error) -> Void) throws(ISO.`9075`.Error) -> Void

            public init(
                _ header: Census.Sweep.Header,
                sweeps: Cardinal,
                summaries: Swift.Int64,
                parts: @escaping @Sendable (_ each: (Census.Sweep.Part) throws(ISO.`9075`.Error) -> Void) throws(ISO.`9075`.Error) -> Void
            ) {
                self.header = header
                self.sweeps = sweeps
                self.summaries = summaries
                self.parts = parts
            }

            public init(_ sweep: Census.Sweep, sweeps: Cardinal, summaries: Swift.Int64) {
                self.init(sweep.header, sweeps: sweeps, summaries: summaries) { each throws(ISO.`9075`.Error) in
                    for part in sweep.parts { try each(part) }
                }
            }
        }
    }

    extension Census.Query.Sweeping {
        public static var chunk: Swift.Int { 100 }
    }

    extension Census.Query.Sweeping: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Sweep.Recorded {
            let held = try Census.Sweep.Record.of(run: header.run).fetch.count(connection) > 0
            let last = try Census.Sweep.Record.last.fetch.one(connection).flatMap { $0 }
            let id = Census.Sweep.ID((last ?? 0) + 1)
            let stored = try Census.Sweep.Record.newest.fetch.one(connection).flatMap { $0 }
            let newest = stored.map { $0.seconds > header.at.seconds ? $0 : header.at } ?? header.at
            let keeping = !held && header.at.seconds >= newest.seconds - summaries * 86_400

            var chunk = Chunk(header)
            var checks: Swift.UInt = 0
            var lint: Swift.UInt = 0
            var results = 0
            var green = 0
            var red = 0
            var linted = false
            try parts { part throws(ISO.`9075`.Error) in
                if chunk.parts >= Self.chunk, !part.follows {
                    let written = try Census.Query.Parting(chunk.sweep, results: keeping ? id : nil).run(connection)
                    checks += Swift.UInt(written.checks)
                    lint += Swift.UInt(written.lint)
                    chunk = Chunk(header)
                }
                switch part {
                case .result(let result):
                    results += 1
                    if result.state == .green { green += 1 }
                    if result.state == .red { red += 1 }

                case .lint(_, let counted, _):
                    if !counted.isEmpty { linted = true }

                default:
                    break
                }
                chunk.append(part)
            }
            let written = try Census.Query.Parting(chunk.sweep, results: keeping ? id : nil).run(connection)
            checks += Swift.UInt(written.checks)
            lint += Swift.UInt(written.lint)
            let recorded = { (kept: Swift.Int) in
                Census.Sweep.Recorded(checks: Cardinal(checks), lint: Cardinal(lint), results: Cardinal(Swift.UInt(kept)))
            }
            if held { return recorded(0) }

            try Census.Sweep.Record.insertion([Census.Sweep.Record(header, id: id, results: results, green: green, red: red)]).execute(connection)
            let latest = try Census.Sweep.Record.latest(kind: header.kind.rawValue).fetch.one(connection).flatMap { $0 } ?? header.at
            let day = Census.Result.Day.day(header.at.seconds)
            if keeping {
                try Census.Query.Storing(header.jobs.map { Census.Sweep.Job.Record($0, sweep: id) }).run(connection)
                if day == Census.Result.Day.day(latest.seconds) { try Census.Query.Summarizing(header.kind, day: day).run(connection) }
            }
            if linted {
                let totals = try Census.Lint.Total.Summed.all.fetch.all(connection).compactMap(Census.Lint.Total.init)
                try Census.Query.Storing(totals.map { Census.Lint.Total.Record($0, sweep: id) }).run(connection)
            }
            try Census.Query.Expiring(before: newest, summaries: summaries).run(connection)
            try Census.Query.Retaining(newest: sweeps).run(connection)
            let kept = Swift.Int(clamping: try Census.Result.Record.of(sweep: id).fetch.count(connection))
            if kept > 0 { try Census.Query.Signalling(header.kind).run(connection) }
            return recorded(kept)
        }
    }
#endif
