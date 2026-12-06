#if Store
    import Cardinal
    public import Census
    import Census_SQL
    import Git
    public import ISO_9075_Call_Level_Interface
    import SQL
    import SQL_Macros
    public import Tagged
    import Time

    extension Census.Store {
        /// How long the results of a sweep are kept, and its jobs and the days of its results: 14 and 90 days, counted
        /// back from the latest sweep recorded (census#8).
        public static var resultDays: Int64 { 14 }
        public static var summaryDays: Int64 { 90 }

        /// Writes what `sweep` found, in one write. A check, or a lint count, for the same repository, head and kind,
        /// or tool, is replaced when the sweep finished at the same time or later than the one that wrote it, and kept
        /// when it finished earlier. A check that says nothing of the head (``Census/Check/State/isVerdict`` is false)
        /// never replaces one that does, and one that does always replaces one that does not. A check's `since` stays
        /// while its state stays, and is the replacing sweep's `at` when its state changes. The counts by rule of a
        /// repository and tool are replaced as a whole when this sweep's lint of them is the latest.
        ///
        /// The sweep itself is kept once, by its run: a sweep recorded again keeps nothing new. It is kept with its
        /// jobs, its results when it is within the 14 days of results, and the fleet's lint totals by rule after it
        /// when it linted. Each day its results fall on is summed again from the results kept. Then results older than
        /// 14 days, and jobs and days older than 90, counted from the latest sweep, are removed. So sweeps may be
        /// recorded in any order, and one recorded twice changes nothing.
        public func record(_ sweep: Census.Sweep) async throws(ISO.`9075`.Error) -> Census.Sweep.Recorded {
            try await database.write { connection throws(ISO.`9075`.Error) in try Self.record(sweep, on: connection) }
        }

        /// Writes on `connection` what ``record(_:)`` writes. Of two rows of the sweep with one key the last is kept,
        /// because PostgreSQL refuses a statement that writes one row twice.
        public static func record(
            _ sweep: Census.Sweep,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Sweep.Recorded {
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
            let checked = try upsert(order.compactMap { checks[$0] }, on: connection)
            let linted = try upsert(counted.compactMap { lint[$0] }, on: connection)
            try replaceRules(of: sweep, on: connection)
            let recorded = { (results: Swift.Int) in
                Census.Sweep.Recorded(checks: Cardinal(Swift.UInt(checked)), lint: Cardinal(Swift.UInt(linted)), results: Cardinal(Swift.UInt(results)))
            }

            if try Census.Sweep.Record.where({ $0.run.eq(sweep.run) }).fetch.count(connection) > 0 { return recorded(0) }
            let last = try Census.Sweep.Record.select { $0.id.max() }.fetch.one(connection).flatMap { $0 }
            let id = Census.Sweep.ID((last ?? 0) + 1)
            try Census.Sweep.Record.insert { Census.Sweep.Record(sweep, id: id) }.execute(connection)
            let newest = try Census.Sweep.Record.select { $0.at.max() }.fetch.one(connection).flatMap { $0 } ?? sweep.at
            var kept = 0
            if sweep.at.seconds >= newest.seconds - summaryDays * 86_400 {
                try insert(sweep.jobs.map { Census.Sweep.Job.Record($0, sweep: id) }, on: connection)
            }
            if sweep.at.seconds >= newest.seconds - resultDays * 86_400 {
                var results: [Swift.String: Census.Result.Record] = [:]
                for result in sweep.results.map({ Census.Result.Record($0, sweep: id) }) { results[result.repository] = result }
                try insert(Swift.Array(results.values), on: connection)
                kept = results.count
                try summarize(sweep.kind, day: Census.Result.Day.day(sweep.at.seconds), on: connection)
            }
            if !sweep.lint.isEmpty {
                let totals = Census.Lint.Total.of(try Census.Lint.Count.Record.fetch.all(connection).compactMap(Census.Lint.Count.init))
                try insert(totals.map { Census.Lint.Total.Record($0, sweep: id) }, on: connection)
            }
            try prune(before: newest, on: connection)
            if kept > 0 { try signal(sweep.kind, on: connection) }
            return recorded(kept)
        }

        /// Replaces the counts by rule of each repository and tool `sweep` linted whose latest lint is this sweep's:
        /// its counts take the place of every count held, so a rule that fell to zero is gone. A tool that did not
        /// measure the repository leaves it no count.
        static func replaceRules(
            of sweep: Census.Sweep,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            guard !sweep.lint.isEmpty else { return }
            let latest = try Census.Lint.Record.latest(repository: nil, tool: nil).fetch.all(connection)
            var replaced: Swift.Set<Swift.String> = []
            for row in latest where row.run == sweep.run && row.at == sweep.at {
                replaced.insert("\(row.repository)\u{0}\(row.tool)")
            }
            for tool in Census.Lint.Tool.allCases {
                let repositories = sweep.lint
                    .filter { $0.tool == tool }
                    .map { $0.repository.underlying.lowercased() }
                    .filter { replaced.contains("\($0)\u{0}\(tool.rawValue)") }
                var start = repositories.startIndex
                while start < repositories.endIndex {
                    let end = min(start + batch, repositories.endIndex)
                    let named = repositories[start..<end]
                        .map { repository -> ISO.`9075`.Fragment in "\(bind: repository)" }
                        .joined(separator: ", ")
                    try #sql(
                        """
                        DELETE FROM \(Census.Lint.Count.Record.self)
                        WHERE "tool" = \(bind: tool.rawValue) AND "repository" IN (\(named))
                        """,
                        as: Void.self
                    )
                    .execute(connection)
                    start = end
                }
            }
            var counts: [Swift.String: Census.Lint.Count.Record] = [:]
            for count in sweep.rules.map(Census.Lint.Count.Record.init) where replaced.contains("\(count.repository)\u{0}\(count.tool)") {
                counts["\(count.repository)\u{0}\(count.tool)\u{0}\(count.rule)\u{0}\(count.severity)"] = count
            }
            try insert(Swift.Array(counts.values), on: connection)
        }

        /// Sums again the results kept of every sweep of `kind` that finished on `day`, one row per repository.
        static func summarize(
            _ kind: Census.Check.Kind,
            day: Swift.Int,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            let from = Time.Instant(secondsSinceUnixEpoch: Swift.Int64(day) * 86_400)
            let to = Time.Instant(secondsSinceUnixEpoch: Swift.Int64(day + 1) * 86_400)
            let sweeps = try Census.Sweep.Record
                .where { $0.kind.eq(kind.rawValue) && $0.at.gte(from) && $0.at.lt(to) }
                .fetch.all(connection)
                .compactMap(Census.Sweep.Held.init)
            var results: [Swift.String: [Census.Result]] = [:]
            for held in sweeps {
                let rows = try Census.Result.Record.where { $0.sweep.eq(held.id.underlying) }.fetch.all(connection)
                for result in rows.compactMap({ Census.Result($0, of: held) }) {
                    results[result.repository.underlying, default: []].append(result)
                }
            }
            try #sql(
                """
                DELETE FROM \(Census.Result.Day.Record.self) WHERE "kind" = \(bind: kind.rawValue) AND "day" = \(bind: day)
                """,
                as: Void.self
            )
            .execute(connection)
            try insert(results.values.compactMap { Census.Result.Day($0, day: day) }.map(Census.Result.Day.Record.init), on: connection)
        }

        /// Derives again the signals of every repository on `kind` from the results kept of that kind, and puts them in
        /// the place of the signals of that kind held.
        static func signal(
            _ kind: Census.Check.Kind,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            let sweeps = try Census.Sweep.Record
                .where { $0.kind.eq(kind.rawValue) }
                .fetch.all(connection)
                .compactMap(Census.Sweep.Held.init)
            var results: [Swift.String: [Census.Result]] = [:]
            for held in sweeps {
                let rows = try Census.Result.Record.where { $0.sweep.eq(held.id.underlying) }.fetch.all(connection)
                for result in rows.compactMap({ Census.Result($0, of: held) }) {
                    results[result.repository.underlying, default: []].append(result)
                }
            }
            try #sql(
                """
                DELETE FROM \(Census.Signal.Record.self) WHERE "kind" = \(bind: kind.rawValue)
                """,
                as: Void.self
            )
            .execute(connection)
            try insert(results.values.flatMap(Census.Signal.found(in:)).map(Census.Signal.Record.init), on: connection)
        }

        /// Removes the results of the sweeps that finished more than 14 days before `newest`, and the jobs and days
        /// more than 90 days before it. The sweeps and the lint totals stay.
        static func prune(
            before newest: Time.Instant,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            let results = Time.Instant(secondsSinceUnixEpoch: newest.seconds - resultDays * 86_400)
            let summaries = Time.Instant(secondsSinceUnixEpoch: newest.seconds - summaryDays * 86_400)
            try #sql(
                """
                DELETE FROM \(Census.Result.Record.self)
                WHERE "sweep" IN (SELECT s."id" FROM \(Census.Sweep.Record.self) s WHERE s."at" < \(bind: results))
                """,
                as: Void.self
            )
            .execute(connection)
            try #sql(
                """
                DELETE FROM \(Census.Sweep.Job.Record.self)
                WHERE "sweep" IN (SELECT s."id" FROM \(Census.Sweep.Record.self) s WHERE s."at" < \(bind: summaries))
                """,
                as: Void.self
            )
            .execute(connection)
            try #sql(
                """
                DELETE FROM \(Census.Result.Day.Record.self) WHERE "day" < \(bind: Census.Result.Day.day(summaries.seconds))
                """,
                as: Void.self
            )
            .execute(connection)
        }
    }

    extension Census.Store {
        /// The sweeps kept, newest first, of every kind or of `kind`: at most `limit`, without their jobs and totals.
        /// With `sweep`, that sweep alone, with its jobs and the lint totals after it; none when it is not kept.
        public func sweeps(
            kind: Census.Check.Kind? = nil,
            sweep: Census.Sweep.ID? = nil,
            limit: Swift.Int = 60
        ) async throws(ISO.`9075`.Error) -> [Census.Sweep.Held] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                if let sweep {
                    guard
                        let row = try Census.Sweep.Record.where({ $0.id.eq(sweep.underlying) }).fetch.one(connection),
                        let held = Census.Sweep.Held(row)
                    else { return [] }
                    let jobs = try Census.Sweep.Job.Record.where { $0.sweep.eq(sweep.underlying) }.fetch.all(connection)
                    let totals = try Census.Lint.Total.Record.where { $0.sweep.eq(sweep.underlying) }.fetch.all(connection)
                    return [
                        held.with(
                            jobs: jobs.map(Census.Sweep.Job.init),
                            totals: totals.compactMap(Census.Lint.Total.init).sorted(by: Census.Lint.Total.precedes)
                        )
                    ]
                }
                let rows: [Census.Sweep.Record]
                if let kind {
                    rows = try Census.Sweep.Record.where { $0.kind.eq(kind.rawValue) }.fetch.all(connection)
                } else {
                    rows = try Census.Sweep.Record.fetch.all(connection)
                }
                return Swift.Array(rows.compactMap(Census.Sweep.Held.init).sorted { $0.id.underlying > $1.id.underlying }.prefix(limit))
            }
        }

        /// Every result of `repository` kept, newest first, of every kind or of `kind`.
        public func results(
            repository: Census.Repository.ID,
            kind: Census.Check.Kind? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Result] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                let rows = try Census.Result.Record.where { $0.repository.eq(repository.underlying.lowercased()) }.fetch.all(connection)
                var sweeps: [Swift.Int: Census.Sweep.Held] = [:]
                for id in Swift.Set(rows.map(\.sweep)) {
                    if let row = try Census.Sweep.Record.where({ $0.id.eq(id) }).fetch.one(connection), let held = Census.Sweep.Held(row) {
                        sweeps[id] = held
                    }
                }
                return rows
                    .compactMap { row in sweeps[row.sweep].flatMap { Census.Result(row, of: $0) } }
                    .filter { kind == nil || $0.kind == kind }
                    .sorted { $0.at.seconds != $1.at.seconds ? $0.at.seconds > $1.at.seconds : $0.kind.rawValue < $1.kind.rawValue }
            }
        }

        /// The signals held, of every repository or of `repository`, by repository, kind and signal.
        public func signals(repository: Census.Repository.ID? = nil) async throws(ISO.`9075`.Error) -> [Census.Signal.Found] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                let rows: [Census.Signal.Record]
                if let repository {
                    rows = try Census.Signal.Record.where { $0.repository.eq(repository.underlying.lowercased()) }.fetch.all(connection)
                } else {
                    rows = try Census.Signal.Record.fetch.all(connection)
                }
                let place = Swift.Dictionary(uniqueKeysWithValues: Census.Signal.allCases.enumerated().map { ($1, $0) })
                return rows.compactMap(Census.Signal.Found.init).sorted { first, second in
                    if first.repository != second.repository { return first.repository.underlying < second.repository.underlying }
                    if first.kind != second.kind { return first.kind.rawValue < second.kind.rawValue }
                    return (place[first.signal] ?? 0) < (place[second.signal] ?? 0)
                }
            }
        }

        /// The days of `repository` kept, newest first, of every kind or of `kind`.
        public func days(
            repository: Census.Repository.ID,
            kind: Census.Check.Kind? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Result.Day] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                try Census.Result.Day.Record.where { $0.repository.eq(repository.underlying.lowercased()) }
                    .fetch.all(connection)
                    .compactMap(Census.Result.Day.init)
                    .filter { kind == nil || $0.kind == kind }
                    .sorted { $0.day != $1.day ? $0.day > $1.day : $0.kind.rawValue < $1.kind.rawValue }
            }
        }

        /// The latest counts by rule, of every repository or of `repository`, of every tool or of `tool`, of every
        /// rule or of `rule`, ordered by repository, tool, the most findings first, and rule.
        public func counts(
            repository: Census.Repository.ID? = nil,
            tool: Census.Lint.Tool? = nil,
            rule: Swift.String? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Lint.Count] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                let rows: [Census.Lint.Count.Record]
                if let repository {
                    rows = try Census.Lint.Count.Record.where { $0.repository.eq(repository.underlying.lowercased()) }.fetch.all(connection)
                } else if let rule {
                    rows = try Census.Lint.Count.Record.where { $0.rule.eq(rule) }.fetch.all(connection)
                } else {
                    rows = try Census.Lint.Count.Record.fetch.all(connection)
                }
                return rows
                    .compactMap(Census.Lint.Count.init)
                    .filter { (tool == nil || $0.tool == tool) && (rule == nil || $0.rule == rule) }
                    .sorted { first, second in
                        if first.repository != second.repository {
                            return first.repository.underlying.utf8.lexicographicallyPrecedes(second.repository.underlying.utf8)
                        }
                        if first.tool != second.tool { return first.tool.rawValue < second.tool.rawValue }
                        if first.findings != second.findings { return first.findings > second.findings }
                        return first.rule.utf8.lexicographicallyPrecedes(second.rule.utf8)
                    }
            }
        }
    }
#endif
