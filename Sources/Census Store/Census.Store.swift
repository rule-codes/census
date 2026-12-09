#if Store
    public import Cardinal
    public import Census
    import Census_Rules
    import Census_SQL
    import Census_Schema
    import Git
    public import GitHub
    public import ISO_9075_Call_Level_Interface
    public import SQL
    import SQL_Macros
    public import SQL_Migrations
    public import Tagged
    public import Time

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
            let ingestion = try store(reading, into: nil, on: connection)
            try proceed()
            try Census.Rules<Database>.derive(run: ingestion.run, on: connection)
            return ingestion
        }

        /// Stores `reading` as a new run, or, when `existing` is given, adds it to that run: a revision it reads takes
        /// the place of the one the run held of its repository. Only the clean revisions of the repositories read are
        /// looked up, so the work grows with the reading and not with the store.
        static func store(
            _ reading: Census.Run.Reading,
            into existing: Census.Run.ID?,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            try proceed()
            let run: Census.Run
            if let existing {
                run = Census.Run(id: existing, name: reading.name, at: reading.at)
            } else {
                let lastRun = try Census.Run.Record.select { $0.id.max() }.fetch.one(connection).flatMap { $0 }
                run = Census.Run(id: .init((lastRun ?? 0) + 1), name: reading.name, at: reading.at)
            }
            let lastRevision = try Census.Revision.Record.select { $0.id.max() }.fetch.one(connection).flatMap { $0 }
            var next = (lastRevision ?? 0) + 1
            let names = Swift.Array(Swift.Set(reading.revisions.filter { !$0.revision.dirty }.map { $0.revision.repository.id.underlying }))
            var known: [Key: Int] = [:]
            var start = names.startIndex
            while start < names.endIndex {
                let end = min(start + batch, names.endIndex)
                let listed = names[start..<end].map { name -> ISO.`9075`.Fragment in "\(bind: name)" }.joined(separator: ", ")
                let clean = try #sql(
                    """
                    SELECT "id", "repository", "head", "reader" FROM \(Census.Revision.Record.self)
                    WHERE NOT "dirty" AND "repository" IN (\(listed))
                    """,
                    as: Clean.self
                )
                .fetch.all(connection)
                for row in clean {
                    known[Key(repository: row.repository, head: row.head, reader: row.reader)] = row.id
                }
                start = end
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
                declarations += facts.declarations
                    .filter { $0.access == .public }
                    .map { .init($0, revision: revision, repository: facts.revision.repository.id) }
                traits += facts.traits.map { .init($0, revision: revision) }
                requirements += facts.requirements.map { .init($0, revision: revision) }
                imports += facts.imports.map { .init($0, revision: revision) }
                failures += facts.failures.map { .init($0, revision: revision, repository: facts.revision.repository.id) }
            }

            try proceed()
            if existing == nil {
                try Census.Run.Record.insert { Census.Run.Record(run) }.execute(connection)
            } else {
                try leave(run.id, repositories: reading.revisions.map { $0.revision.repository.id.underlying }, on: connection)
            }
            try insert(revisions, on: connection)
            if let first = revisions.first?.id { try stamp(from: first, on: connection) }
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
            return .init(run: run.id, stored: Cardinal(UInt(revisions.count)), known: Cardinal(UInt(joined.count - revisions.count)))
        }

        /// Gives each revision from the id `first` on the class census's inventory holds for its repository, where it
        /// holds one. A revision of a repository the inventory states no class of keeps the class it was given: none,
        /// for one read from a checkout.
        static func stamp(
            from first: Int,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            try proceed()
            try #sql(
                """
                UPDATE \(Census.Revision.Record.self) SET "class" = (
                    SELECT p."class" FROM \(Census.Placement.Record.self) p
                    WHERE p."owner" || '/' || LOWER(p."name") = LOWER(\(Census.Revision.Record.self)."repository")
                )
                WHERE "id" >= \(bind: first) AND EXISTS (
                    SELECT 1 FROM \(Census.Placement.Record.self) p
                    WHERE p."owner" || '/' || LOWER(p."name") = LOWER(\(Census.Revision.Record.self)."repository")
                        AND p."class" IS NOT NULL
                )
                """,
                as: Void.self
            )
            .execute(connection)
        }

        /// Inserts `rows` in batches, a statement each.
        static func insert<Row: SQL::SQL.Table>(
            _ rows: [Row],
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) where Row.QueryOutput == Row {
            var start = rows.startIndex
            while start < rows.endIndex {
                try proceed()
                let end = min(start + batch, rows.endIndex)
                try Row.insert { Array(rows[start..<end]) }.execute(connection)
                start = end
            }
        }

        /// Throws when the task that stores was cancelled: the work of a request ends with the request, and what it
        /// wrote is rolled back. It is asked before each statement of a write, so a cancelled write ends after the
        /// statement that runs.
        public static func proceed() throws(ISO.`9075`.Error) {
            if Task.isCancelled { throw .transaction("cancelled: the write was given up and is rolled back") }
        }

        /// Removes from `run` the revisions it holds of `repositories`, compared as GitHub compares names.
        static func leave(
            _ run: Census.Run.ID,
            repositories: [Swift.String],
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            let names = Swift.Array(Swift.Set(repositories.map { $0.lowercased() }))
            var start = names.startIndex
            while start < names.endIndex {
                try proceed()
                let end = min(start + batch, names.endIndex)
                let listed = names[start..<end].map { name -> ISO.`9075`.Fragment in "\(bind: name)" }.joined(separator: ", ")
                try #sql(
                    """
                    DELETE FROM \(Census.Run.Member.self)
                    WHERE "run" = \(bind: run.underlying) AND "revision" IN (
                        SELECT "id" FROM \(Census.Revision.Record.self) WHERE LOWER("repository") IN (\(listed))
                    )
                    """,
                    as: Void.self
                )
                .execute(connection)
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

        /// Removes on `connection` what ``prune(keeping:holding:)`` removes. The database counts what each run holds:
        /// the revisions the kept runs hold together are those whose latest run is kept, so a count per latest run is
        /// all that is read, one row a run. The revisions no run holds are found once, and each table of facts is
        /// cleared of them by its index on the revision, in its own statement, because SQLite cascades a delete only
        /// where foreign keys were switched on.
        public static func prune(
            keeping count: Cardinal,
            holding revisions: Cardinal,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            try proceed()
            let latest = try #sql(
                """
                SELECT "latest" AS "run", COUNT(*) AS "revisions"
                FROM (SELECT MAX("run") AS "latest" FROM \(Census.Run.Member.self) GROUP BY "revision") AS "held"
                GROUP BY "latest"
                """,
                as: Latest.self
            )
            .fetch.all(connection)
            var held: [Int: Int] = [:]
            for row in latest { held[row.run] = row.revisions }
            let runs = try Census.Run.Record.select { $0.id }.fetch.all(connection).sorted(by: >)
            var kept = 0
            var holding = 0
            for run in runs {
                let joined = holding + (held[run] ?? 0)
                if kept > 0, kept >= Int(clamping: count) || joined > Int(clamping: revisions) { break }
                holding = joined
                kept += 1
            }
            if kept < runs.count {
                let oldest = runs[kept - 1]
                try proceed()
                try Census.Rules<Database>.pruneDerived(before: oldest, on: connection)
                try proceed()
                try #sql(
                    """
                    DELETE FROM \(Census.Run.Member.self) WHERE "run" < \(bind: oldest)
                    """,
                    as: Void.self
                )
                .execute(connection)
                try proceed()
                try #sql(
                    """
                    DELETE FROM \(Census.Run.Record.self) WHERE "id" < \(bind: oldest)
                    """,
                    as: Void.self
                )
                .execute(connection)
            }
            try proceed()
            let orphans = try #sql(
                """
                SELECT "id" FROM \(Census.Revision.Record.self)
                WHERE NOT EXISTS (
                    SELECT 1 FROM \(Census.Run.Member.self) WHERE \(Census.Run.Member.self)."revision" = \(Census.Revision.Record.self)."id"
                )
                """,
                as: Int.self
            )
            .fetch.all(connection)
            var start = orphans.startIndex
            while start < orphans.endIndex {
                let end = min(start + batch, orphans.endIndex)
                let listed = orphans[start..<end].map { id -> ISO.`9075`.Fragment in "\(bind: id)" }.joined(separator: ", ")
                try orphaned(Census.Package.Record.self, listed).execute(connection)
                try orphaned(Census.Dependency.Record.self, listed).execute(connection)
                try orphaned(Census.Trait.Record.self, listed).execute(connection)
                try orphaned(Census.Product.Record.self, listed).execute(connection)
                try orphaned(Census.Target.Record.self, listed).execute(connection)
                try orphaned(Census.Requirement.Record.self, listed).execute(connection)
                try orphaned(Census.Declaration.Record.self, listed).execute(connection)
                try orphaned(Census.Import.Record.self, listed).execute(connection)
                try orphaned(Census.Failure.Record.self, listed).execute(connection)
                try proceed()
                try #sql(
                    """
                    DELETE FROM \(Census.Revision.Record.self) WHERE "id" IN (\(listed))
                    """,
                    as: Void.self
                )
                .execute(connection)
                start = end
            }
        }

        /// The statement that removes the rows of `table` of the revisions `listed`, which no run holds.
        static func orphaned<Row: SQL::SQL.Table>(_ table: Row.Type, _ listed: ISO.`9075`.Fragment) throws(ISO.`9075`.Error) -> SQL.Expression<Void> {
            try proceed()
            return #sql(
                """
                DELETE FROM \(table) WHERE "revision" IN (\(listed))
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
                try Self.ingest(reading, carrying: run, within: fleet, on: connection)
            }
        }

        /// Stores on `connection` what ``ingest(_:carrying:within:)`` stores. The database copies the carried members:
        /// only the repositories of the new run are read back, one row a repository, to leave out those the fleet no
        /// longer holds.
        public static func ingest(
            _ reading: Census.Run.Reading,
            carrying run: Census.Run.ID?,
            within fleet: Swift.Set<Census.Repository.ID>? = nil,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            let latest = try Census.Run.Record.select { $0.id.max() }.fetch.one(connection).flatMap { $0 }
            let carried = run?.underlying ?? latest
            let ingestion = try Self.store(reading, into: nil, on: connection)
            guard let carried else {
                try proceed()
                try Census.Rules<Database>.derive(run: ingestion.run, on: connection)
                return ingestion
            }
            try proceed()
            try #sql(
                """
                INSERT INTO \(Census.Run.Member.self) ("run", "revision", "origin", "organization")
                SELECT \(bind: ingestion.run.underlying), m."revision", m."origin", m."organization"
                FROM \(Census.Run.Member.self) m
                JOIN \(Census.Revision.Record.self) r ON r."id" = m."revision"
                WHERE m."run" = \(bind: carried) AND NOT EXISTS (
                    SELECT 1 FROM \(Census.Run.Member.self) n
                    JOIN \(Census.Revision.Record.self) s ON s."id" = n."revision"
                    WHERE n."run" = \(bind: ingestion.run.underlying) AND LOWER(s."repository") = LOWER(r."repository")
                )
                """,
                as: Void.self
            )
            .execute(connection)
            if let fleet {
                let kept = Swift.Set(fleet.map { $0.underlying.lowercased() })
                let read = Swift.Set(reading.revisions.map { $0.revision.repository.id.underlying.lowercased() })
                try proceed()
                let members = try #sql(
                    """
                    SELECT m."revision" AS "revision", r."repository" AS "repository"
                    FROM \(Census.Run.Member.self) m JOIN \(Census.Revision.Record.self) r ON r."id" = m."revision"
                    WHERE m."run" = \(bind: ingestion.run.underlying)
                    """,
                    as: Owned.self
                )
                .fetch.all(connection)
                let leaving = members.filter {
                    let repository = $0.repository.lowercased()
                    return !read.contains(repository) && !kept.contains(repository)
                }
                try leave(ingestion.run, repositories: leaving.map(\.repository), on: connection)
            }
            try proceed()
            try Census.Rules<Database>.derive(run: ingestion.run, on: connection)
            let held = try Census.Run.Member.where { $0.run.eq(ingestion.run.underlying) }.fetch.count(connection)
            let known = Swift.max(0, Swift.Int(clamping: held) - Swift.Int(clamping: ingestion.stored))
            return .init(run: ingestion.run, stored: ingestion.stored, known: Cardinal(Swift.UInt(known)))
        }

        /// Adds `reading` to the latest run when that run is named `reading.name` and none is stored after it: one
        /// reading sent in parts is one run. Otherwise it is stored as a new run that carries the latest, as
        /// ``ingest(_:carrying:within:)`` stores it.
        public func ingest(
            _ reading: Census.Run.Reading,
            joining: Census.Run.Joining,
            within fleet: Swift.Set<Census.Repository.ID>? = nil
        ) async throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            try await database.write { connection throws(ISO.`9075`.Error) in
                try Self.ingest(reading, joining: joining, within: fleet, on: connection)
            }
        }

        /// Stores on `connection` what ``ingest(_:joining:within:)`` stores.
        public static func ingest(
            _ reading: Census.Run.Reading,
            joining: Census.Run.Joining,
            within fleet: Swift.Set<Census.Repository.ID>? = nil,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            if joining == .latest, let last = try Census.Run.Record.select({ $0.id.max() }).fetch.one(connection).flatMap({ $0 }),
                let latest = try Census.Run.Record.where({ $0.id.eq(last) }).fetch.one(connection),
                latest.name == reading.name
            {
                let run = Census.Run.ID(latest.id)
                let ingestion = try Self.store(reading, into: run, on: connection)
                try proceed()
                try Census.Rules<Database>.derive(run: run, on: connection)
                return ingestion
            }
            return try Self.ingest(reading, carrying: nil, within: fleet, on: connection)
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
                        row.measured = excluded.measured
                        row.findings = excluded.findings
                        row.notes = excluded.notes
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

    extension Census.Store {
        /// Writes what `harness` found, in one write, and answers how many results it wrote. The result of a repository
        /// and tool replaces the one held when its run started at the same time or later, and is kept out when it
        /// started earlier, so runs may be recorded in any order. Of two results of one repository the last is kept.
        public func record(_ harness: Census.Harness) async throws(ISO.`9075`.Error) -> Cardinal {
            try await database.write { connection throws(ISO.`9075`.Error) in try Self.record(harness, on: connection) }
        }

        public static func record(
            _ harness: Census.Harness,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Cardinal {
            var rows: [Swift.String: Census.Harness.Result.Record] = [:]
            var order: [Swift.String] = []
            for row in harness.results.map(Census.Harness.Result.Record.init) {
                let key = "\(row.repository)\u{0}\(row.tool)"
                if rows.updateValue(row, forKey: key) == nil { order.append(key) }
            }
            let kept = order.compactMap { rows[$0] }
            var written = 0
            var start = kept.startIndex
            while start < kept.endIndex {
                let end = min(start + batch, kept.endIndex)
                written += try Census.Harness.Result.Record.insert(
                    values: { Swift.Array(kept[start..<end]) },
                    onConflict: { ($0.repository, $0.tool) },
                    where: { _ in return [] },
                    doUpdate: { row, excluded in
                        row.head = excluded.head
                        row.verdict = excluded.verdict
                        row.reason = excluded.reason
                        row.before = excluded.before
                        row.after = excluded.after
                        row.run = excluded.run
                        row.at = excluded.at
                    },
                    where: { row, excluded in row.at.lte(excluded.at) }
                )
                .returning { $0.tool }
                .fetch.all(connection).count
                start = end
            }
            return Cardinal(UInt(written))
        }

        /// The latest result of the harness in each repository for each tool, of every repository or of `repository`,
        /// of every tool or of `tool`, by repository and then by tool.
        public func harness(
            repository: Census.Repository.ID? = nil,
            tool: Swift.String? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Harness.Result] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                // WHY: one row per repository and tool, a few hundred in all: filtered here rather than in SQL.
                try Census.Harness.Result.Record.fetch.all(connection)
                    .filter { row in
                        (repository.map { row.repository == $0.underlying.lowercased() } ?? true) && (tool.map { row.tool == $0 } ?? true)
                    }
                    .compactMap(Census.Harness.Result.init)
                    .sorted { first, second in
                        if first.repository != second.repository {
                            return first.repository.underlying.utf8.lexicographicallyPrecedes(second.repository.underlying.utf8)
                        }
                        return first.tool.utf8.lexicographicallyPrecedes(second.tool.utf8)
                    }
            }
        }
    }

    extension Census.Store {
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
            try replaceAllocations(of: sweep, on: connection)
            try replaceHops(of: sweep, on: connection)
            let recorded = { (results: Swift.Int) in
                Census.Sweep.Recorded(checks: Cardinal(Swift.UInt(checked)), lint: Cardinal(Swift.UInt(linted)), results: Cardinal(Swift.UInt(results)))
            }

            if try Census.Sweep.Record.where({ $0.run.eq(sweep.run) }).fetch.count(connection) > 0 { return recorded(0) }
            let last = try Census.Sweep.Record.select { $0.id.max() }.fetch.one(connection).flatMap { $0 }
            let id = Census.Sweep.ID((last ?? 0) + 1)
            try Census.Sweep.Record.insert { Census.Sweep.Record(sweep, id: id) }.execute(connection)
            let newest = try Census.Sweep.Record.select { $0.at.max() }.fetch.one(connection).flatMap { $0 } ?? sweep.at
            var kept = 0
            if sweep.at.seconds >= newest.seconds - Kept.summaries * 86_400 {
                try insert(sweep.jobs.map { Census.Sweep.Job.Record($0, sweep: id) }, on: connection)
            }
            if sweep.at.seconds >= newest.seconds - Kept.results * 86_400 {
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
            day: Census.Result.Day.Number,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            let from = Time.Instant(secondsSinceUnixEpoch: Swift.Int64(day.underlying) * 86_400)
            let to = Time.Instant(secondsSinceUnixEpoch: Swift.Int64(day.underlying + 1) * 86_400)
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
                DELETE FROM \(Census.Result.Day.Record.self) WHERE "kind" = \(bind: kind.rawValue) AND "day" = \(bind: day.underlying)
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
            let results = Time.Instant(secondsSinceUnixEpoch: newest.seconds - Kept.results * 86_400)
            let summaries = Time.Instant(secondsSinceUnixEpoch: newest.seconds - Kept.summaries * 86_400)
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
                DELETE FROM \(Census.Result.Day.Record.self) WHERE "day" < \(bind: Census.Result.Day.day(summaries.seconds).underlying)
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
            limit: Cardinal = 60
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
                let rows: [Census.Sweep.Record] =
                    if let kind {
                        try Census.Sweep.Record.where { $0.kind.eq(kind.rawValue) }.fetch.all(connection)
                    } else {
                        try Census.Sweep.Record.fetch.all(connection)
                    }
                return Swift.Array(rows.compactMap(Census.Sweep.Held.init).sorted { $0.id.underlying > $1.id.underlying }.prefix(Swift.Int(clamping: limit)))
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
                return
                    rows
                    .compactMap { row in sweeps[row.sweep].flatMap { Census.Result(row, of: $0) } }
                    .filter { kind == nil || $0.kind == kind }
                    .sorted { $0.at.seconds != $1.at.seconds ? $0.at.seconds > $1.at.seconds : $0.kind.rawValue < $1.kind.rawValue }
            }
        }

        /// The signals held, of every repository or of `repository`, by repository, kind and signal.
        public func signals(repository: Census.Repository.ID? = nil) async throws(ISO.`9075`.Error) -> [Census.Signal.Found] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                let rows: [Census.Signal.Record] =
                    if let repository {
                        try Census.Signal.Record.where { $0.repository.eq(repository.underlying.lowercased()) }.fetch.all(connection)
                    } else {
                        try Census.Signal.Record.fetch.all(connection)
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
                let rows: [Census.Lint.Count.Record] =
                    if let repository {
                        try Census.Lint.Count.Record.where { $0.repository.eq(repository.underlying.lowercased()) }.fetch.all(connection)
                    } else if let rule {
                        try Census.Lint.Count.Record.where { $0.rule.eq(rule) }.fetch.all(connection)
                    } else {
                        try Census.Lint.Count.Record.fetch.all(connection)
                    }
                return
                    rows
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

    extension Census.Store {
        /// Stores `listing` in census's inventory, in one write, and answers how many rows it wrote. Each repository it
        /// lists is held where it says; what the inventory states of it changes only where the row states something.
        /// A complete listing removes the repositories of the owners it names that it does not list; a repository it
        /// lists under another owner than the one held, and that states nothing, keeps what was stated of it. An owner
        /// it does not name keeps its rows. Of two placements of one repository the last is kept.
        public func place(_ listing: Census.Placement.Listing) async throws(ISO.`9075`.Error) -> Cardinal {
            try await database.write { connection throws(ISO.`9075`.Error) in try Self.place(listing, on: connection) }
        }

        public static func place(
            _ listing: Census.Placement.Listing,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Cardinal {
            try proceed()
            var held = Inventory(try Census.Placement.Record.fetch.all(connection))
            let named = Swift.Set(listing.owners.map { $0.underlying.lowercased() })
            var listed: [Swift.String: Census.Placement.Record] = [:]
            for placement in listing.placements {
                let row = Census.Placement.Record(placement, at: listing.at)
                listed[Inventory.key(row)] = placement.statement == .init() ? held.rows[Inventory.key(row)].map { row.stating($0) } ?? row : row
            }
            var moved: [Swift.String: Census.Placement.Record] = [:]
            if listing.complete {
                for (key, row) in held.rows where named.contains(row.owner) && listed[key] == nil {
                    moved[row.name.lowercased()] = moved[row.name.lowercased()] == nil ? row : nil
                    held.rows[key] = nil
                }
            }
            for (key, row) in listed {
                if held.rows[key] == nil, let from = moved[row.name.lowercased()], row.class == nil, row.readme == nil {
                    held.rows[key] = row.stating(from)
                } else {
                    held.rows[key] = row
                }
            }
            try held.write(on: connection)
            try refreshDerived(on: connection)
            return Cardinal(Swift.UInt(listed.count))
        }

        /// States `statements` in census's inventory, in one write, each in the place of what was stated of its
        /// repository, and answers how many it stated. A repository the inventory does not hold is added where
        /// `placing` says it is held; when one is held nowhere the answer names it, and nothing is written.
        public func state(
            _ statements: [(GitHub.Repository.Slug, Census.Repository.Statement)],
            placing placements: [Census.Placement] = [],
            at: Time.Instant
        ) async throws(ISO.`9075`.Error) -> Swift.Result<Cardinal, Census.Repository.Statement.Refusal> {
            try await database.write { connection throws(ISO.`9075`.Error) in
                try Self.state(statements, placing: placements, at: at, on: connection)
            }
        }

        public static func state(
            _ statements: [(GitHub.Repository.Slug, Census.Repository.Statement)],
            placing placements: [Census.Placement] = [],
            at: Time.Instant,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Swift.Result<Cardinal, Census.Repository.Statement.Refusal> {
            try proceed()
            var held = Inventory(try Census.Placement.Record.fetch.all(connection))
            let placing = Swift.Dictionary(
                placements.map { (Inventory.key(Census.Placement.Record($0, at: at)), $0) },
                uniquingKeysWith: { _, last in last }
            )
            var unplaced: [Swift.String] = []
            for (repository, statement) in statements {
                let key = "\(repository.owner.underlying.lowercased())/\(repository.name.underlying.lowercased())"
                let base: Census.Placement
                if let row = held.rows[key], let placement = Census.Placement(row) {
                    base = placing[key] ?? placement
                } else if let placement = placing[key] {
                    base = placement
                } else {
                    unplaced.append(repository.description)
                    continue
                }
                held.rows[key] = Census.Placement.Record(
                    Census.Placement(
                        repository: base.repository,
                        visibility: base.visibility,
                        archived: base.archived,
                        description: base.description,
                        statement: statement
                    ),
                    at: held.rows[key]?.at ?? at
                )
            }
            guard unplaced.isEmpty else { return .failure(.init(unplaced: unplaced)) }
            try held.write(on: connection)
            try clear(statements.filter { $0.1.class == nil }.map(\.0), on: connection)
            try refreshDerived(on: connection)
            return .success(Cardinal(Swift.UInt(statements.count)))
        }

        /// Clears stale derived tables across runs and re-derives the latest run after placements change.
        static func refreshDerived(
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            try proceed()
            try Census.Rules<Database>.clearDerived(on: connection)
            if let latest = try Census.Rules<Database>.latest(on: connection) {
                try proceed()
                try Census.Rules<Database>.derive(run: latest, on: connection)
            }
        }

        /// Takes the class from each revision of `repositories`: the inventory states none of them.
        static func clear(
            _ repositories: [GitHub.Repository.Slug],
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            for repository in repositories {
                try proceed()
                try #sql(
                    """
                    UPDATE \(Census.Revision.Record.self) SET "class" = NULL
                    WHERE LOWER("repository") = \(bind: repository.description.lowercased())
                    """,
                    as: Void.self
                )
                .execute(connection)
            }
        }

        /// The rows of census's inventory, by owner and name lowercased, written back whole.
        struct Inventory {
            var rows: [Swift.String: Census.Placement.Record]

            init(_ rows: [Census.Placement.Record]) {
                self.rows = Swift.Dictionary(rows.map { (Self.key($0), $0) }, uniquingKeysWith: { _, last in last })
            }

            static func key(_ row: Census.Placement.Record) -> Swift.String { "\(row.owner)/\(row.name.lowercased())" }

            /// Puts the rows in the place of every row held, and gives every revision the class its repository's row
            /// states, where one states one.
            func write(on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
                try proceed()
                try #sql("DELETE FROM \(Census.Placement.Record.self)", as: Void.self).execute(connection)
                try insert(rows.keys.sorted().compactMap { rows[$0] }, on: connection)
                try stamp(from: 0, on: connection)
            }
        }

        /// Every placement held, of every owner or of `owner`, of every repository or of `repository`, each compared
        /// as GitHub compares names; by owner and then by name, each by its bytes lowercased.
        public func placements(
            owner: GitHub.Owner.Login? = nil,
            repository: Census.Repository.ID? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Placement] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                // WHY: one row per repository, about a thousand in all: filtered here rather than in SQL.
                try Census.Placement.Record.fetch.all(connection)
                    .compactMap(Census.Placement.init)
                    .filter { placement in
                        (owner.map { placement.repository.owner.underlying.lowercased() == $0.underlying.lowercased() } ?? true)
                            && (repository.map { placement.repository.description.lowercased() == $0.underlying.lowercased() } ?? true)
                    }
                    .sorted { first, second in
                        let (a, b) = (first.repository.owner.underlying.lowercased(), second.repository.owner.underlying.lowercased())
                        if a != b { return a.utf8.lexicographicallyPrecedes(b.utf8) }
                        return first.repository.name.underlying.lowercased().utf8.lexicographicallyPrecedes(second.repository.name.underlying.lowercased().utf8)
                    }
            }
        }

        /// The latest timestamp recorded on any placement row, in seconds since the Unix epoch; none when no placement
        /// is stored.
        public func placed() async throws(ISO.`9075`.Error) -> Int64? {
            try await database.read { connection throws(ISO.`9075`.Error) in
                try Census.Placement.Record.select { $0.at.max() }.fetch.one(connection).flatMap { $0 }.map(\.seconds)
            }
        }
    }
#endif
