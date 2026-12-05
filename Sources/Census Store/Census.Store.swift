#if Store
    public import Cardinal
    public import Census
    import Census_SQL
    import Census_Schema
    import Git
    public import ISO_9075_Call_Level_Interface
    public import SQL
    import SQL_Macros
    public import SQL_Migrations
    public import Tagged
    import Time

    extension Census {
        /// The census over any ISO 9075 database: it installs the schema, ingests what a run read, and reads runs back.
        public struct Store<Database: ISO.`9075`.Database>: Sendable {
            public let database: Database

            public init(_ database: Database) {
                self.database = database
            }
        }
    }

    extension Census.Store {
        /// Brings the database to the current schema version.
        public func install() async throws(SQL.Migrator<Database>.Error) {
            try await Census_Schema::Census_Schema.migrator(for: Database.self).migrate(database)
        }

        /// Stores what a run read, in one write: a failure leaves the database as it was.
        public func ingest(_ reading: Census.Run.Reading) async throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            try await database.write { connection throws(ISO.`9075`.Error) in try Self.ingest(reading, on: connection) }
        }

        /// The runs stored, oldest first.
        public func runs() async throws(ISO.`9075`.Error) -> [Census.Run] {
            try await database.read { connection throws(ISO.`9075`.Error) in try Self.runs(on: connection) }
        }

        /// How many rows of each kind are stored.
        public func tally() async throws(ISO.`9075`.Error) -> Census.Tally {
            try await database.read { connection throws(ISO.`9075`.Error) in try Self.tally(on: connection) }
        }
    }

    extension Census.Store {
        /// The most rows one insert carries, so that its bindings stay under every engine's limit.
        static var batch: Int { 500 }

        /// Stores `reading` as a new run. A clean revision already stored keeps its facts and only joins the run; a dirty
        /// one is stored anew each time, because its facts are not its commit's. Of a revision's sources only what a rule
        /// reads is stored: its public declarations, and how many public members each target declares. Its extensions,
        /// members, member uses and written references are a reading's alone, which the JSON tables keep.
        public static func ingest(
            _ reading: Census.Run.Reading,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            let lastRun = try Census.Run.Record.select { $0.id.max() }.fetch.one(connection).flatMap { $0 }
            let run = Census.Run(id: .init((lastRun ?? 0) + 1), name: reading.name, at: reading.at)
            let lastRevision = try Census.Revision.Record.select { $0.id.max() }.fetch.one(connection).flatMap { $0 }
            var next = (lastRevision ?? 0) + 1
            let clean = try Census.Revision.Record
                .where { !$0.dirty }
                .select { ($0.repository, $0.head, $0.reader, $0.id) }
                .fetch.all(connection)
            var known: [Key: Int] = [:]
            for (repository, head, reader, id) in clean {
                known[Key(repository: repository, head: head, reader: reader)] = id
            }

            var joined: [Census.Run.Member] = []
            var revisions: [Census.Revision.Record] = []
            var packages: [Census.Package.Record] = []
            var dependencies: [Census.Dependency.Record] = []
            var products: [Census.Product.Record] = []
            var targets: [Census.Target.Record] = []
            var declarations: [Census.Declaration.Record] = []
            var traits: [Census.Trait.Record] = []
            var requirements: [Census.Requirement.Record] = []
            var imports: [Census.Import.Record] = []
            var failures: [Census.Failure.Record] = []
            var governed: [Census.Revision.Governed] = []
            var seen: Set<Int> = []
            for facts in reading.revisions {
                let key = Key(facts.revision)
                if !facts.revision.dirty, let id = known[key] {
                    if seen.insert(id).inserted {
                        joined.append(.init(run: run.id, revision: .init(id), repository: facts.revision.repository))
                    }
                    continue
                }
                let id = next
                next += 1
                if !facts.revision.dirty { known[key] = id }
                seen.insert(id)
                let revision = Census.Revision.ID(id)
                joined.append(.init(run: run.id, revision: revision, repository: facts.revision.repository))
                revisions.append(.init(facts, id: revision))
                packages += facts.packages.map { .init($0, of: facts.revision.repository.id, revision: revision) }
                dependencies += facts.dependencies.map { .init($0, revision: revision) }
                products += facts.products.map { .init($0, revision: revision) }
                let exposed = facts.exposed
                var members: [Census.Revision.Exposed: UInt] = [:]
                for member in facts.members where member.access == .public {
                    members[.init(package: member.package, target: member.target), default: 0] += 1
                }
                targets += facts.targets.map {
                    let key = Census.Revision.Exposed(package: $0.package, target: $0.name)
                    return .init($0, revision: revision, exposed: exposed.contains(key), members: Cardinal(members[key] ?? 0))
                }
                governed += facts.metadata.governs.enumerated().map { .init($1, at: Cardinal(UInt($0)), revision: revision) }
                declarations += facts.declarations
                    .filter { $0.access == .public }
                    .map { .init($0, revision: revision, repository: facts.revision.repository.id) }
                traits += facts.traits.map { .init($0, revision: revision) }
                requirements += facts.requirements.map { .init($0, revision: revision) }
                imports += facts.imports.map { .init($0, revision: revision) }
                failures += facts.failures.map { .init($0, revision: revision, repository: facts.revision.repository.id) }
            }

            try Census.Run.Record.insert { Census.Run.Record(run) }.execute(connection)
            try insert(revisions, on: connection)
            try insert(joined, on: connection)
            try insert(packages, on: connection)
            try insert(dependencies, on: connection)
            try insert(products, on: connection)
            try insert(targets, on: connection)
            try insert(declarations, on: connection)
            try insert(traits, on: connection)
            try insert(requirements, on: connection)
            try insert(imports, on: connection)
            try insert(failures, on: connection)
            try insert(governed, on: connection)
            return .init(run: run.id, stored: Cardinal(UInt(revisions.count)), known: Cardinal(UInt(joined.count - revisions.count)))
        }

        /// Inserts `rows` in batches, a statement each.
        static func insert<Row: SQL::SQL.Table>(
            _ rows: [Row],
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) where Row.QueryOutput == Row {
            var start = rows.startIndex
            while start < rows.endIndex {
                let end = min(start + batch, rows.endIndex)
                try Row.insert { Array(rows[start..<end]) }.execute(connection)
                start = end
            }
        }

        public static func runs(on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Run] {
            try Census.Run.Record.order(by: \.id).fetch.all(connection).map(Census.Run.init)
        }

        public static func tally(on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Tally {
            .init(
                revisions: try Census.Revision.Record.fetch.count(connection),
                packages: try Census.Package.Record.fetch.count(connection),
                dependencies: try Census.Dependency.Record.fetch.count(connection),
                products: try Census.Product.Record.fetch.count(connection),
                targets: try Census.Target.Record.fetch.count(connection),
                declarations: try Census.Declaration.Record.fetch.count(connection),
                traits: try Census.Trait.Record.fetch.count(connection),
                requirements: try Census.Requirement.Record.fetch.count(connection),
                imports: try Census.Import.Record.fetch.count(connection),
                failures: try Census.Failure.Record.fetch.count(connection)
            )
        }
    }

    extension Census.Store {
        /// Keeps the latest runs, at most `count` of them and no more than together hold `revisions` revisions, and
        /// removes every earlier run and every revision that no kept run holds, with its facts. The latest run is kept
        /// whatever it holds. A revision a kept run shares with a removed one stays. So the facts stored never exceed
        /// `revisions` revisions, or the latest run's when it holds more.
        public func prune(keeping count: Cardinal, holding revisions: Cardinal) async throws(ISO.`9075`.Error) {
            try await database.write { connection throws(ISO.`9075`.Error) in
                try Self.prune(keeping: count, holding: revisions, on: connection)
            }
        }

        /// Removes on `connection` what ``prune(keeping:holding:)`` removes. Each table is cleared in its own statement,
        /// because SQLite cascades a delete only where foreign keys were switched on.
        public static func prune(
            keeping count: Cardinal,
            holding revisions: Cardinal,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            var held: [Int: Set<Int>] = [:]
            for (run, revision) in try Census.Run.Member.select({ ($0.run, $0.revision) }).fetch.all(connection) {
                held[run, default: []].insert(revision)
            }
            let runs = try Census.Run.Record.select { $0.id }.fetch.all(connection).sorted(by: >)
            var kept = 0
            var holding: Set<Int> = []
            for run in runs {
                let joined = holding.union(held[run] ?? [])
                if kept > 0, kept >= Int(clamping: count) || joined.count > Int(clamping: revisions) { break }
                holding = joined
                kept += 1
            }
            guard kept < runs.count else { return }
            let oldest = runs[kept - 1]
            try #sql(
                """
                DELETE FROM \(Census.Run.Member.self) WHERE "run" < \(bind: oldest)
                """,
                as: Void.self
            )
            .execute(connection)
            try #sql(
                """
                DELETE FROM \(Census.Run.Record.self) WHERE "id" < \(bind: oldest)
                """,
                as: Void.self
            )
            .execute(connection)
            try orphaned(Census.Package.Record.self).execute(connection)
            try orphaned(Census.Dependency.Record.self).execute(connection)
            try orphaned(Census.Trait.Record.self).execute(connection)
            try orphaned(Census.Product.Record.self).execute(connection)
            try orphaned(Census.Target.Record.self).execute(connection)
            try orphaned(Census.Requirement.Record.self).execute(connection)
            try orphaned(Census.Declaration.Record.self).execute(connection)
            try orphaned(Census.Import.Record.self).execute(connection)
            try orphaned(Census.Failure.Record.self).execute(connection)
            try orphaned(Census.Revision.Governed.self).execute(connection)
            try #sql(
                """
                DELETE FROM \(Census.Revision.Record.self)
                WHERE NOT EXISTS (
                    SELECT 1 FROM \(Census.Run.Member.self) WHERE \(Census.Run.Member.self)."revision" = \(Census.Revision.Record.self)."id"
                )
                """,
                as: Void.self
            )
            .execute(connection)
        }

        /// The statement that removes the rows of `table` whose revision no run holds. It is an anti-join: PostgreSQL
        /// runs `NOT IN` over a subquery row by row once the subquery outgrows its working memory.
        static func orphaned<Row: SQL::SQL.Table>(_ table: Row.Type) -> SQL.Expression<Void> {
            #sql(
                """
                DELETE FROM \(table)
                WHERE NOT EXISTS (
                    SELECT 1 FROM \(Census.Run.Member.self) WHERE \(Census.Run.Member.self)."revision" = \(table)."revision"
                )
                """,
                as: Void.self
            )
        }
    }

    extension Census.Store {
        /// Stores `reading` as a new run that also holds every revision of `run`, or of the latest run, whose repository
        /// `reading` did not read: a run made after one repository was pushed, without reading the rest again. Nothing
        /// new is stored for a carried revision; it only joins the run. When `within` names the repositories the fleet
        /// holds now, a repository outside it is not carried: one archived, made private or renamed leaves the run. With
        /// no run stored, it is `reading` alone.
        public func ingest(
            _ reading: Census.Run.Reading,
            carrying run: Census.Run.ID?,
            within fleet: Swift.Set<Census.Repository.ID>? = nil
        ) async throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            try await database.write { connection throws(ISO.`9075`.Error) in
                let latest = try Census.Run.Record.select { $0.id.max() }.fetch.one(connection).flatMap { $0 }
                let carried = run?.underlying ?? latest
                let ingestion = try Self.ingest(reading, on: connection)
                guard let carried else { return ingestion }
                let read = Swift.Set(reading.revisions.map { $0.revision.repository.id.underlying.lowercased() })
                let kept = fleet.map { Swift.Set($0.map { $0.underlying.lowercased() }) }
                let repositories = Swift.Dictionary(
                    try Census.Revision.Record.select { ($0.id, $0.repository) }.fetch.all(connection),
                    uniquingKeysWith: { first, _ in first }
                )
                let members = try Census.Run.Member.where { $0.run.eq(carried) }.fetch.all(connection)
                let joining =
                    members
                    .filter { member in
                        let repository = (repositories[member.revision] ?? "").lowercased()
                        return !read.contains(repository) && kept.map { $0.contains(repository) } ?? true
                    }
                    .map { Census.Run.Member(run: ingestion.run, carrying: $0) }
                try Self.insert(joining, on: connection)
                return .init(run: ingestion.run, stored: ingestion.stored, known: ingestion.known + Cardinal(Swift.UInt(joining.count)))
            }
        }
    }

    extension Census.Store {
        /// The head the latest run holds of each repository: the commit of its clean revision that this reader's version
        /// read. A repository the run holds only dirty, or as another version read it, has none, so it is read again.
        public func heads() async throws(ISO.`9075`.Error) -> [Census.Repository.ID: Swift.String] {
            try await database.read { connection throws(ISO.`9075`.Error) in try Self.heads(on: connection) }
        }

        public static func heads(
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> [Census.Repository.ID: Swift.String] {
            guard let latest = try Census.Run.Record.select({ $0.id.max() }).fetch.one(connection).flatMap({ $0 }) else { return [:] }
            let members = Swift.Set(try Census.Run.Member.where { $0.run.eq(latest) }.select { $0.revision }.fetch.all(connection))
            let revisions = try Census.Revision.Record
                .where { !$0.dirty && $0.reader.eq(Census.Revision.Facts.version.underlying) }
                .select { ($0.id, $0.repository, $0.head) }
                .fetch.all(connection)
            var heads: [Census.Repository.ID: Swift.String] = [:]
            for (id, repository, head) in revisions where members.contains(id) {
                heads[Census.Repository.ID(repository)] = head
            }
            return heads
        }
    }

    extension Census.Store {
        /// The repositories `run`, or the latest run, read; none when no run is stored.
        public func repositories(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> [Census.Repository.ID] {
            try await database.read { connection throws(ISO.`9075`.Error) in try Self.repositories(in: run, on: connection) }
        }

        /// The repositories `run`, or the latest run, read, each once.
        public static func repositories(
            in run: Census.Run.ID?,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> [Census.Repository.ID] {
            let latest = try Census.Run.Record.select { $0.id.max() }.fetch.one(connection).flatMap { $0 }
            guard let asked = run?.underlying ?? latest else { return [] }
            let members = Swift.Set(try Census.Run.Member.where { $0.run.eq(asked) }.select { $0.revision }.fetch.all(connection))
            let revisions = try Census.Revision.Record.select { ($0.id, $0.repository) }.fetch.all(connection)
            return revisions.filter { members.contains($0.0) }.map { Census.Repository.ID($0.1) }
        }
    }

    extension Census.Store {
        /// Writes what `sweep` found, in one write: a check, or a lint count, for the same repository, head and kind,
        /// or tool, is replaced when the sweep finished at the same time or later than the one that wrote it, and kept
        /// when it finished earlier. A check that says nothing of the head (``Census/Check/State/isVerdict`` is false)
        /// never replaces one that does, and one that does always replaces one that does not. So sweeps may be recorded
        /// in any order, and one recorded twice changes nothing. A check's `since` stays while its state stays, and is the
        /// replacing sweep's `at` when its state changes.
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
            return .init(checks: Cardinal(Swift.UInt(checked)), lint: Cardinal(Swift.UInt(linted)))
        }

        /// Inserts `rows` in batches, a statement each, replacing a row of the same key as ``record(_:)`` says; how many
        /// rows were inserted or replaced.
        static func upsert(
            _ rows: [Census.Check.Record],
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Swift.Int {
            var written = 0
            var start = rows.startIndex
            while start < rows.endIndex {
                let end = min(start + batch, rows.endIndex)
                written += try Census.Check.Record.insert(
                    values: { Swift.Array(rows[start..<end]) },
                    onConflict: { ($0.repository, $0.head, $0.kind) },
                    where: { _ in return [] },
                    doUpdate: { row, excluded in
                        row.since = #sql(
                            """
                            CASE WHEN \(Census.Check.Record.self)."state" = "excluded"."state"
                                THEN \(Census.Check.Record.self)."since" ELSE "excluded"."at" END
                            """,
                            as: Time.Instant.self
                        )
                        row.state = excluded.state
                        row.detail = excluded.detail
                        row.run = excluded.run
                        row.at = excluded.at
                    },
                    where: { _, _ in Self.replaces }
                )
                .returning { $0.kind }
                .fetch.all(connection).count
                start = end
            }
            return written
        }

        /// When an incoming check replaces the stored one of its key: a verdict replaces a check that is none, or one
        /// written by a sweep that finished at the same time or earlier; a check that is no verdict replaces only
        /// another that is none, written at the same time or earlier.
        static var replaces: SQL.Expression<Swift.Bool> {
            let verdicts = Census.Check.State.allCases.filter(\.isVerdict)
                .map { state -> ISO.`9075`.Fragment in "\(bind: state.description)" }
                .joined(separator: ", ")
            return #sql(
                """
                CASE WHEN "excluded"."state" IN (\(verdicts))
                    THEN \(Census.Check.Record.self)."state" NOT IN (\(verdicts))
                        OR \(Census.Check.Record.self)."at" <= "excluded"."at"
                    ELSE \(Census.Check.Record.self)."state" NOT IN (\(verdicts))
                        AND \(Census.Check.Record.self)."at" <= "excluded"."at"
                END
                """,
                as: Swift.Bool.self
            )
        }

        /// Inserts `rows` in batches, a statement each, replacing a row of the same key that a sweep wrote at the same
        /// time or earlier; how many rows were inserted or replaced.
        static func upsert(
            _ rows: [Census.Lint.Record],
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Swift.Int {
            var written = 0
            var start = rows.startIndex
            while start < rows.endIndex {
                let end = min(start + batch, rows.endIndex)
                written += try Census.Lint.Record.insert(
                    values: { Swift.Array(rows[start..<end]) },
                    onConflict: { ($0.repository, $0.head, $0.tool) },
                    where: { _ in return [] },
                    doUpdate: { row, excluded in
                        row.findings = excluded.findings
                        row.run = excluded.run
                        row.at = excluded.at
                    },
                    where: { row, excluded in row.at.lte(excluded.at) }
                )
                .returning { $0.tool }
                .fetch.all(connection).count
                start = end
            }
            return written
        }
    }

    extension Census.Store {
        /// The latest check of each repository on each kind, as ``Census/Pages/checks(repository:kind:state:)`` asks,
        /// ordered by repository and then by kind.
        public func checks(
            repository: Census.Repository.ID? = nil,
            kind: Census.Check.Kind? = nil,
            state: Census.Check.State? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Check] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                try Self.checks(repository: repository, kind: kind, state: state, on: connection)
            }
        }

        public static func checks(
            repository: Census.Repository.ID?,
            kind: Census.Check.Kind?,
            state: Census.Check.State?,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> [Census.Check] {
            let rows = try Census.Check.Record.latest(repository: repository, kind: kind, state: state).fetch.all(connection)
            var latest: [Swift.String: Census.Check] = [:]
            for check in rows.compactMap(Census.Check.init) {
                let key = "\(check.repository.underlying)\u{0}\(check.kind.rawValue)"
                if let held = latest[key], held.head.description >= check.head.description { continue }
                latest[key] = check
            }
            let kinds = Census.Check.Kind.allCases
            return latest.values.sorted { first, second in
                if first.repository != second.repository {
                    return first.repository.underlying.utf8.lexicographicallyPrecedes(second.repository.underlying.utf8)
                }
                return (kinds.firstIndex(of: first.kind) ?? 0) < (kinds.firstIndex(of: second.kind) ?? 0)
            }
        }

        /// The latest lint count of each repository for each tool, as ``Census/Pages/lint(repository:tool:)`` asks,
        /// ordered by repository and then by tool.
        public func lint(
            repository: Census.Repository.ID? = nil,
            tool: Census.Lint.Tool? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Lint] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                try Self.lint(repository: repository, tool: tool, on: connection)
            }
        }

        public static func lint(
            repository: Census.Repository.ID?,
            tool: Census.Lint.Tool?,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> [Census.Lint] {
            let rows = try Census.Lint.Record.latest(repository: repository, tool: tool).fetch.all(connection)
            var latest: [Swift.String: Census.Lint] = [:]
            for count in rows.compactMap(Census.Lint.init) {
                let key = "\(count.repository.underlying)\u{0}\(count.tool.rawValue)"
                if let held = latest[key], held.head.description >= count.head.description { continue }
                latest[key] = count
            }
            let tools = Census.Lint.Tool.allCases
            return latest.values.sorted { first, second in
                if first.repository != second.repository {
                    return first.repository.underlying.utf8.lexicographicallyPrecedes(second.repository.underlying.utf8)
                }
                return (tools.firstIndex(of: first.tool) ?? 0) < (tools.firstIndex(of: second.tool) ?? 0)
            }
        }
    }
#endif
