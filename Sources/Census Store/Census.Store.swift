#if Store
    public import Cardinal
    public import Census
    import Census_Rules
    import Census_Schema
    import Census_SQL
    import Git
    public import GitHub
    public import ISO_9075_Call_Level_Interface
    public import SQL
    import SQL_Macros
    public import SQL_Migrations
    public import Tagged
    public import Time

    extension Census {
        @frozen public struct Store<Database: ISO.`9075`.Database>: Sendable {
            public let database: Database

            public init(_ database: Database) {
                self.database = database
            }
        }
    }

    extension Census.Store {
        public func install() async throws(SQL.Migrator<Database>.Error) {
            try await Census_Schema::Census_Schema.migrator(for: Database.self).migrate(database)
        }

        public func ingest(_ reading: Census.Run.Reading) async throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            try await database.write { connection throws(ISO.`9075`.Error) in try Self.ingest(reading, on: connection) }
        }

        public func runs() async throws(ISO.`9075`.Error) -> [Census.Run] {
            try await database.read { connection throws(ISO.`9075`.Error) in try Self.runs(on: connection) }
        }

        public func tally() async throws(ISO.`9075`.Error) -> Census.Tally {
            try await database.read { connection throws(ISO.`9075`.Error) in try Self.tally(on: connection) }
        }
    }

    extension Census.Store {
        static var batch: Int { 500 }

        public static func ingest(
            _ reading: Census.Run.Reading,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            let ingestion = try store(reading, into: nil, on: connection)
            try proceed()
            try Census.Rules<Database>.derive(run: ingestion.run, on: connection)
            return ingestion
        }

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
            var tracked: [Tracked] = []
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
                let stored = Census.Revision.Record(facts, id: revision)
                revisions.append(stored)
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
                var owned: [Census.Revision.Owner: [Census.Member]] = [:]
                for member in facts.members {
                    owned[.init(package: member.package, target: member.target, path: member.owner), default: []].append(member)
                }
                let declared: [Census.Declaration.Record] = facts.declarations
                    .filter { $0.access == .public }
                    .map {
                        let key = Census.Revision.Owner(package: $0.package, target: $0.target, path: $0.path)
                        let members = owned[key] ?? []
                        return .init(
                            $0,
                            revision: revision,
                            repository: facts.revision.repository.id,
                            shape: Census.Shape.text(of: $0, members: members),
                            layout: $0.hasLayout ? $0.layout(of: members) : ""
                        )
                    }
                declarations += declared
                if !facts.revision.dirty {
                    tracked.append(
                        .init(
                            repository: facts.revision.repository.id.underlying,
                            head: stored.head,
                            declarations: declared.filter(\.hasLayout)
                        )
                    )
                }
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
            try track(tracked, at: run.at, on: connection)
            return .init(run: run.id, stored: Cardinal(UInt(revisions.count)), known: Cardinal(UInt(joined.count - revisions.count)))
        }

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

        static func insert<Row: SQL::SQL.Table>(
            _ rows: [Row],
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) where Row.QueryOutput == Row {
            try SQL::SQL.Batch.forEach(rows) { chunk throws(ISO.`9075`.Error) in
                try proceed()
                try Row.insert { Array(chunk) }.execute(connection)
            }
        }

        public static func proceed() throws(ISO.`9075`.Error) {
            if Task.isCancelled { throw .transaction("cancelled: the write was given up and is rolled back") }
        }

        static func leave(
            _ run: Census.Run.ID,
            repositories: [Swift.String],
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            let names = Swift.Array(Swift.Set(repositories.map { $0.lowercased() }))
            try SQL::SQL.Batch.forEach(names) { chunk throws(ISO.`9075`.Error) in
                try proceed()
                let listed = chunk.map { name -> ISO.`9075`.Fragment in "\(bind: name)" }.joined(separator: ", ")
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
        public func prune(keeping count: Cardinal, holding revisions: Cardinal) async throws(ISO.`9075`.Error) {
            try await database.write { connection throws(ISO.`9075`.Error) in
                try Self.prune(keeping: count, holding: revisions, on: connection)
            }
        }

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
                try Census.Rules<Database>.prune(before: Census.Run.ID(oldest), on: connection)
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
        public func ingest(
            _ reading: Census.Run.Reading,
            carrying run: Census.Run.ID?,
            within fleet: Swift.Set<Census.Repository.ID>? = nil
        ) async throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            try await database.write { connection throws(ISO.`9075`.Error) -> Census.Run.Ingestion in
                try Self.ingest(reading, carrying: run, within: fleet, on: connection)
            }
        }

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

        public func ingest(
            _ reading: Census.Run.Reading,
            joining: Census.Run.Joining,
            within fleet: Swift.Set<Census.Repository.ID>? = nil
        ) async throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            try await database.write { connection throws(ISO.`9075`.Error) -> Census.Run.Ingestion in
                try Self.ingest(reading, joining: joining, within: fleet, on: connection)
            }
        }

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
        public func repositories(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> [Census.Repository.ID] {
            try await database.read { connection throws(ISO.`9075`.Error) in try Self.repositories(in: run, on: connection) }
        }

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
        public func checks(
            repository: Census.Repository.ID? = nil,
            kind: Census.Check.Kind? = nil,
            state: Census.Check.State? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Check] {
            try await database.read { connection throws(ISO.`9075`.Error) -> [Census.Check] in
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

        public func lint(
            repository: Census.Repository.ID? = nil,
            tool: Census.Lint.Tool? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Lint] {
            try await database.read { connection throws(ISO.`9075`.Error) -> [Census.Lint] in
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
        public func record(_ interface: Census.Interface) async throws(ISO.`9075`.Error) -> Cardinal {
            try await database.write { connection throws(ISO.`9075`.Error) in try Self.record(interface, on: connection) }
        }

        public static func record(
            _ interface: Census.Interface,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Cardinal {
            let held = Census.Interface.Record(interface)
            let repository = held.repository
            let later = try Census.Interface.Record.where { $0.repository.eq(repository) && $0.at.gt(held.at) }.fetch.count(connection)
            guard later == 0 else { return 0 }
            try Census.Interface.Record.where { $0.repository.eq(repository) }.delete().execute(connection)
            try Census.Interface.Symbol.Record.where { $0.repository.eq(repository) }.delete().execute(connection)
            try Census.Interface.Record.insert { held }.execute(connection)
            let rows = interface.symbols.enumerated().map { Census.Interface.Symbol.Record($0.element, of: interface.repository, at: Cardinal(UInt($0.offset))) }
            var start = rows.startIndex
            while start < rows.endIndex {
                let end = min(start + batch, rows.endIndex)
                try Census.Interface.Symbol.Record.insert { Swift.Array(rows[start..<end]) }.execute(connection)
                start = end
            }
            return Cardinal(UInt(rows.count))
        }

        public func interface(repository: Census.Repository.ID) async throws(ISO.`9075`.Error) -> Census.Interface? {
            try await database.read { connection throws(ISO.`9075`.Error) -> Census.Interface? in
                try Self.interface(repository: repository, on: connection)
            }
        }

        public static func interface(
            repository: Census.Repository.ID,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Interface? {
            let key = repository.underlying.lowercased()
            let rows = try Census.Interface.Record.where { $0.repository.eq(key) }.fetch.all(connection)
            guard let held = rows.first, let head = Git.Object.ID(rawValue: held.head) else { return nil }
            let symbols = try Census.Interface.Symbol.Record.where { $0.repository.eq(key) }
                .order(by: \.ordinal)
                .fetch.all(connection)
                .map(Census.Interface.Symbol.init)
            return Census.Interface(repository: repository, head: head, platform: held.platform, run: held.run, at: held.at, symbols: symbols)
        }
    }

    extension Census.Store {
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

        public func harness(
            repository: Census.Repository.ID? = nil,
            tool: Swift.String? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Harness.Result] {
            try await database.read { connection throws(ISO.`9075`.Error) -> [Census.Harness.Result] in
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
        public func record(_ sweep: Census.Sweep) async throws(ISO.`9075`.Error) -> Census.Sweep.Recorded {
            try await database.write { connection throws(ISO.`9075`.Error) in try Self.record(sweep, on: connection) }
        }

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
        public func sweeps(
            kind: Census.Check.Kind? = nil,
            sweep: Census.Sweep.ID? = nil,
            limit: Cardinal = 60
        ) async throws(ISO.`9075`.Error) -> [Census.Sweep.Held] {
            try await database.read { connection throws(ISO.`9075`.Error) -> [Census.Sweep.Held] in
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

        public func results(
            repository: Census.Repository.ID,
            kind: Census.Check.Kind? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Result] {
            try await database.read { connection throws(ISO.`9075`.Error) -> [Census.Result] in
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

        public func signals(repository: Census.Repository.ID? = nil) async throws(ISO.`9075`.Error) -> [Census.Signal.Found] {
            try await database.read { connection throws(ISO.`9075`.Error) -> [Census.Signal.Found] in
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

        public func days(
            repository: Census.Repository.ID,
            kind: Census.Check.Kind? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Result.Day] {
            try await database.read { connection throws(ISO.`9075`.Error) -> [Census.Result.Day] in
                try Census.Result.Day.Record.where { $0.repository.eq(repository.underlying.lowercased()) }
                    .fetch.all(connection)
                    .compactMap(Census.Result.Day.init)
                    .filter { kind == nil || $0.kind == kind }
                    .sorted { $0.day != $1.day ? $0.day > $1.day : $0.kind.rawValue < $1.kind.rawValue }
            }
        }

        public func counts(
            repository: Census.Repository.ID? = nil,
            tool: Census.Lint.Tool? = nil,
            rule: Swift.String? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Lint.Count] {
            try await database.read { connection throws(ISO.`9075`.Error) -> [Census.Lint.Count] in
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
            let gone = Swift.Set(listing.gone.map { $0.underlying.lowercased() })
            var moved: [Swift.String: Census.Placement.Record] = [:]
            for (key, row) in held.rows
            where (listing.complete && named.contains(row.owner) || gone.contains(row.owner)) && listed[key] == nil {
                moved[row.name.lowercased()] = moved[row.name.lowercased()] == nil ? row : nil
                held.rows[key] = nil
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

        public func judge(_ verdicts: [Census.Verdict], at: Time.Instant) async throws(ISO.`9075`.Error) -> Cardinal {
            try await database.write { connection throws(ISO.`9075`.Error) -> Cardinal in
                try Self.judge(verdicts, at: at, on: connection)
            }
        }

        public static func judge(
            _ verdicts: [Census.Verdict],
            at: Time.Instant,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Cardinal {
            for verdict in verdicts {
                try proceed()
                try #sql(
                    """
                    DELETE FROM \(Census.Verdict.Record.self) WHERE "report" = \(bind: verdict.report.rawValue) AND "key" = \(bind: verdict.key)
                    """,
                    as: Void.self
                )
                .execute(connection)
            }
            try insert(verdicts.map { Census.Verdict.Record($0, at: at) }, on: connection)
            return Cardinal(Swift.UInt(verdicts.count))
        }

        public func state(
            _ statements: [(GitHub.Repository.Slug, Census.Repository.Statement)],
            placing placements: [Census.Placement] = [],
            at: Time.Instant
        ) async throws(ISO.`9075`.Error) -> Swift.Result<Cardinal, Census.Repository.Statement.Refusal> {
            try await database.write { connection throws(ISO.`9075`.Error) -> Swift.Result<Cardinal, Census.Repository.Statement.Refusal> in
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

        static func refreshDerived(
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            try proceed()
            try Census.Rules<Database>.clear(on: connection)
            if let latest = try Census.Rules<Database>.latest(on: connection) {
                try proceed()
                try Census.Rules<Database>.derive(run: latest, on: connection)
            }
        }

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

        public func placements(
            owner: GitHub.Owner.Login? = nil,
            repository: Census.Repository.ID? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Placement] {
            try await database.read { connection throws(ISO.`9075`.Error) -> [Census.Placement] in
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

        public func placed() async throws(ISO.`9075`.Error) -> Int64? {
            try await database.read { connection throws(ISO.`9075`.Error) -> Int64? in
                try Census.Placement.Record.select { $0.at.max() }.fetch.one(connection).flatMap { $0 }.map(\.seconds)
            }
        }
    }

    extension Census.Store {
        static func replaceAllocations(
            of sweep: Census.Sweep,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            var repositories = Swift.Set(sweep.gates.filter { $0.kind == .allocations }.map { $0.repository.underlying.lowercased() })
            repositories.formUnion(sweep.counts.map { $0.repository.underlying.lowercased() })
            repositories.formUnion(sweep.uncounted.map { $0.repository.underlying.lowercased() })
            for repository in repositories.sorted() {
                try proceed()
                let counted = try Census.Allocation.Count.Record.where { $0.repository.eq(repository) }.select { $0.at.max() }
                    .fetch.one(connection).flatMap { $0 }
                let uncounted = try Census.Allocation.Uncounted.Record.where { $0.repository.eq(repository) }.select { $0.at.max() }
                    .fetch.one(connection).flatMap { $0 }
                let checked = try Census.Check.Record.where { $0.repository.eq(repository) && $0.kind.eq(Census.Check.Kind.allocations.rawValue) }
                    .select { $0.at.max() }
                    .fetch.one(connection).flatMap { $0 }
                let latest = [counted, uncounted, checked].compactMap { $0 }.map(\.seconds).max()
                if let latest, latest > sweep.at.seconds { continue }
                try #sql(
                    """
                    DELETE FROM \(Census.Allocation.Count.Record.self) WHERE "repository" = \(bind: repository)
                    """,
                    as: Void.self
                )
                .execute(connection)
                try #sql(
                    """
                    DELETE FROM \(Census.Allocation.Uncounted.Record.self) WHERE "repository" = \(bind: repository)
                    """,
                    as: Void.self
                )
                .execute(connection)
                try insert(
                    sweep.counts.filter { $0.repository.underlying.lowercased() == repository }.map(Census.Allocation.Count.Record.init),
                    on: connection
                )
                try insert(
                    sweep.uncounted.filter { $0.repository.underlying.lowercased() == repository }.map(Census.Allocation.Uncounted.Record.init),
                    on: connection
                )
            }
        }

        static func replaceHops(
            of sweep: Census.Sweep,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            var repositories = Swift.Set(sweep.gates.filter { $0.kind == .hops }.map { $0.repository.underlying.lowercased() })
            repositories.formUnion(sweep.hops.map { $0.repository.underlying.lowercased() })
            for repository in repositories.sorted() {
                try proceed()
                let counted = try Census.Hop.Count.Record.where { $0.repository.eq(repository) }.select { $0.at.max() }
                    .fetch.one(connection).flatMap { $0 }
                let checked = try Census.Check.Record.where { $0.repository.eq(repository) && $0.kind.eq(Census.Check.Kind.hops.rawValue) }
                    .select { $0.at.max() }
                    .fetch.one(connection).flatMap { $0 }
                let latest = [counted, checked].compactMap { $0 }.map(\.seconds).max()
                if let latest, latest > sweep.at.seconds { continue }
                try #sql(
                    """
                    DELETE FROM \(Census.Hop.Count.Record.self) WHERE "repository" = \(bind: repository)
                    """,
                    as: Void.self
                )
                .execute(connection)
                try insert(
                    sweep.hops.filter { $0.repository.underlying.lowercased() == repository }.map(Census.Hop.Count.Record.init),
                    on: connection
                )
            }
        }

        public func allocations(repository: Census.Repository.ID? = nil) async throws(ISO.`9075`.Error) -> Census.Allocations {
            try await database.read { connection throws(ISO.`9075`.Error) -> Census.Allocations in
                let name = repository?.underlying.lowercased()
                let countRows: [Census.Allocation.Count.Record]
                let uncountedRows: [Census.Allocation.Uncounted.Record]
                let hopRows: [Census.Hop.Count.Record]
                if let name {
                    countRows = try Census.Allocation.Count.Record.where { $0.repository.eq(name) }.fetch.all(connection)
                    uncountedRows = try Census.Allocation.Uncounted.Record.where { $0.repository.eq(name) }.fetch.all(connection)
                    hopRows = try Census.Hop.Count.Record.where { $0.repository.eq(name) }.fetch.all(connection)
                } else {
                    countRows = try Census.Allocation.Count.Record.fetch.all(connection)
                    uncountedRows = try Census.Allocation.Uncounted.Record.fetch.all(connection)
                    hopRows = try Census.Hop.Count.Record.fetch.all(connection)
                }
                let counts = countRows.compactMap(Census.Allocation.Count.init)
                let uncounted = uncountedRows.compactMap(Census.Allocation.Uncounted.init)
                func precedes(_ first: [Swift.String], _ second: [Swift.String]) -> Swift.Bool {
                    for (a, b) in zip(first, second) where a != b { return a.utf8.lexicographicallyPrecedes(b.utf8) }
                    return false
                }
                return Census.Allocations(
                    counts: counts.sorted { precedes([$0.repository.underlying, $0.target, $0.call], [$1.repository.underlying, $1.target, $1.call]) },
                    uncounted: uncounted.sorted {
                        precedes([$0.repository.underlying, $0.reason, $0.target, $0.declaration], [$1.repository.underlying, $1.reason, $1.target, $1.declaration])
                    },
                    hops: hopRows.compactMap(Census.Hop.Count.init).sorted { $0.repository.underlying.utf8.lexicographicallyPrecedes($1.repository.underlying.utf8) }
                )
            }
        }

        public func readiness(of repositories: [Census.Repository.ID]) async throws(ISO.`9075`.Error) -> [Census.Readiness] {
            try await database.read { connection throws(ISO.`9075`.Error) -> [Census.Readiness] in
                var heads: [Swift.String: Git.Object.ID] = [:]
                var texts: [Swift.String: Swift.String] = [:]
                for (repository, head) in try Self.heads(on: connection) {
                    if let id = Git.Object.ID(rawValue: head) {
                        heads[repository.underlying.lowercased()] = id
                        texts[repository.underlying.lowercased()] = head
                    }
                }
                let asked = repositories.compactMap { texts[$0.underlying.lowercased()] }
                var checks: [Swift.String: [Census.Check]] = [:]
                var lint: [Swift.String: [Census.Lint]] = [:]
                var start = asked.startIndex
                while start < asked.endIndex {
                    let end = min(start + Self.batch, asked.endIndex)
                    let named = asked[start..<end].map { head -> ISO.`9075`.Fragment in "\(bind: head)" }.joined(separator: ", ")
                    let checkRows = try #sql(
                        """
                        SELECT c."repository", c."head", c."kind", c."state", c."since", c."detail", c."run", c."at"
                        FROM \(Census.Check.Record.self) c WHERE c."head" IN (\(named))
                        """,
                        as: Census.Check.Record.self
                    )
                    .fetch.all(connection)
                    for check in checkRows.compactMap(Census.Check.init) {
                        checks[check.repository.underlying.lowercased(), default: []].append(check)
                    }
                    let lintRows = try #sql(
                        """
                        SELECT l."repository", l."head", l."tool", l."measured", l."findings", l."notes", l."run", l."at"
                        FROM \(Census.Lint.Record.self) l WHERE l."head" IN (\(named))
                        """,
                        as: Census.Lint.Record.self
                    )
                    .fetch.all(connection)
                    for count in lintRows.compactMap(Census.Lint.init) {
                        lint[count.repository.underlying.lowercased(), default: []].append(count)
                    }
                    start = end
                }
                return repositories.map { repository in
                    let key = repository.underlying.lowercased()
                    return Census.Readiness(repository: repository, head: heads[key], checks: checks[key] ?? [], lint: lint[key] ?? [])
                }
            }
        }
    }

    extension Census.Store {
        public func built(kind: Census.Check.Kind, limit: Cardinal = 60) async throws(ISO.`9075`.Error) -> [Census.Sweep.Built] {
            try await database.read { connection throws(ISO.`9075`.Error) -> [Census.Sweep.Built] in
                let sweeps = try Census.Sweep.Record.where { $0.kind.eq(kind.rawValue) }.fetch.all(connection)
                    .compactMap(Census.Sweep.Held.init)
                    .sorted { $0.id.underlying > $1.id.underlying }
                    .prefix(Swift.Int(clamping: limit))
                var built: [Census.Sweep.Built] = []
                for sweep in sweeps {
                    let rows = try Census.Result.Record.where { $0.sweep.eq(sweep.id.underlying) }.fetch.all(connection)
                    built.append(.init(sweep: sweep, results: rows.compactMap { Census.Result($0, of: sweep) }))
                }
                return built
            }
        }
    }

    extension Census.Store {
        public func candidacy(of repositories: [Census.Repository.ID]) async throws(ISO.`9075`.Error) -> [Census.Candidacy] {
            try await database.read { connection throws(ISO.`9075`.Error) -> [Census.Candidacy] in
                var heads: [Swift.String: Git.Object.ID] = [:]
                var read: [Swift.String: Swift.String] = [:]
                for (repository, head) in try Self.heads(on: connection) {
                    guard let id = Git.Object.ID(rawValue: head) else { continue }
                    heads[repository.underlying.lowercased()] = id
                    read[repository.underlying.lowercased()] = head
                }
                let asked = repositories.compactMap { repository -> (name: Swift.String, head: Swift.String)? in
                    let name = repository.underlying.lowercased()
                    return read[name].map { (name, $0) }
                }
                let verdicts = Census.Check.State.allCases.filter(\.isVerdict)
                    .map { state -> ISO.`9075`.Fragment in "\(bind: state.description)" }
                    .joined(separator: ", ")
                var checks: [Swift.String: [Census.Check]] = [:]
                var lint: [Swift.String: [Census.Lint]] = [:]
                var start = asked.startIndex
                while start < asked.endIndex {
                    try Self.proceed()
                    let end = min(start + Self.batch, asked.endIndex)
                    let named = asked[start..<end].map { each -> ISO.`9075`.Fragment in "\(bind: each.name)" }.joined(separator: ", ")
                    let headed = asked[start..<end].map { each -> ISO.`9075`.Fragment in "\(bind: each.head)" }.joined(separator: ", ")
                    let checkRows = try #sql(
                        """
                        SELECT c."repository", c."head", c."kind", c."state", c."since", c."detail", c."run", c."at"
                        FROM \(Census.Check.Record.self) c
                        WHERE c."repository" IN (\(named)) AND c."state" IN (\(verdicts)) AND c."at" = (
                            SELECT MAX(l."at") FROM \(Census.Check.Record.self) l
                            WHERE l."repository" = c."repository" AND l."kind" = c."kind" AND l."state" IN (\(verdicts))
                        )
                        UNION
                        SELECT c."repository", c."head", c."kind", c."state", c."since", c."detail", c."run", c."at"
                        FROM \(Census.Check.Record.self) c WHERE c."head" IN (\(headed))
                        """,
                        as: Census.Check.Record.self
                    )
                    .fetch.all(connection)
                    for check in checkRows.compactMap(Census.Check.init) {
                        checks[check.repository.underlying.lowercased(), default: []].append(check)
                    }
                    let lintRows = try #sql(
                        """
                        SELECT l."repository", l."head", l."tool", l."measured", l."findings", l."notes", l."run", l."at"
                        FROM \(Census.Lint.Record.self) l WHERE l."head" IN (\(headed))
                        """,
                        as: Census.Lint.Record.self
                    )
                    .fetch.all(connection)
                    for count in lintRows.compactMap(Census.Lint.init) {
                        lint[count.repository.underlying.lowercased(), default: []].append(count)
                    }
                    start = end
                }
                return repositories.map { repository in
                    let key = repository.underlying.lowercased()
                    return Census.Candidacy(repository: repository, head: heads[key], checks: checks[key] ?? [], lint: lint[key] ?? [])
                }
            }
        }

        public func request(_ requests: [Census.Check.Request]) async throws(ISO.`9075`.Error) -> Cardinal {
            let rows = requests.map(Census.Check.Request.Record.init)
            return try await database.write { connection throws(ISO.`9075`.Error) -> Cardinal in
                let held = Swift.Set(try Census.Check.Request.Record.fetch.all(connection).map { "\($0.repository)\u{0}\($0.head)\u{0}\($0.kind)" })
                var seen = held
                let new = rows.filter { seen.insert("\($0.repository)\u{0}\($0.head)\u{0}\($0.kind)").inserted }
                try Self.insert(new, on: connection)
                return Cardinal(Swift.UInt(new.count))
            }
        }

        public func requests() async throws(ISO.`9075`.Error) -> [Census.Check.Request] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                try Census.Check.Request.Record.fetch.all(connection).compactMap(Census.Check.Request.init).sorted { $0.at.seconds < $1.at.seconds }
            }
        }
    }

    extension Census.Store {
        public func record(_ coverage: Census.Coverage) async throws(ISO.`9075`.Error) -> Cardinal {
            try await database.write { connection throws(ISO.`9075`.Error) in try Self.record(coverage, on: connection) }
        }

        public static func record(
            _ coverage: Census.Coverage,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Cardinal {
            let held = Census.Coverage.Record(coverage)
            let repository = held.repository
            let later = try Census.Coverage.Record.where { $0.repository.eq(repository) && $0.at.gt(held.at) }.fetch.count(connection)
            guard later == 0 else { return 0 }
            try Census.Coverage.Record.where { $0.repository.eq(repository) }.delete().execute(connection)
            try Census.Coverage.Function.Record.where { $0.repository.eq(repository) }.delete().execute(connection)
            try Census.Coverage.Record.insert { held }.execute(connection)
            let rows = coverage.functions.enumerated().map {
                Census.Coverage.Function.Record($0.element, of: coverage.repository, at: Cardinal(UInt($0.offset)))
            }
            var start = rows.startIndex
            while start < rows.endIndex {
                let end = min(start + batch, rows.endIndex)
                try Census.Coverage.Function.Record.insert { Swift.Array(rows[start..<end]) }.execute(connection)
                start = end
            }
            return Cardinal(UInt(rows.count))
        }

        public func coverage(repository: Census.Repository.ID) async throws(ISO.`9075`.Error) -> Census.Coverage? {
            try await database.read { connection throws(ISO.`9075`.Error) -> Census.Coverage? in
                try Self.coverage(repository: repository, on: connection)
            }
        }

        public static func coverage(
            repository: Census.Repository.ID,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Coverage? {
            let key = repository.underlying.lowercased()
            let rows = try Census.Coverage.Record.where { $0.repository.eq(key) }.fetch.all(connection)
            guard let held = rows.first, let head = Git.Object.ID(rawValue: held.head),
                let state = Census.Check.State(rawValue: held.state)
            else { return nil }
            let functions = try Census.Coverage.Function.Record.where { $0.repository.eq(key) }
                .order(by: \.ordinal)
                .fetch.all(connection)
                .compactMap(Census.Coverage.Function.init)
            return Census.Coverage(
                repository: repository,
                head: head,
                platform: held.platform,
                run: held.run,
                at: held.at,
                state: state,
                lines: .init(total: Cardinal(UInt(max(0, held.lines))), executed: Cardinal(UInt(max(0, held.executedLines)))),
                passed: held.passed,
                functions: functions
            )
        }
    }

    extension Census.Store {
        public func record(_ conformances: Census.Conformances) async throws(ISO.`9075`.Error) -> Cardinal {
            try await database.write { connection throws(ISO.`9075`.Error) in try Self.record(conformances, on: connection) }
        }

        public static func record(
            _ conformances: Census.Conformances,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Cardinal {
            let held = Census.Conformances.Record(conformances)
            let repository = held.repository
            let later = try Census.Conformances.Record.where { $0.repository.eq(repository) && $0.at.gt(held.at) }.fetch.count(connection)
            guard later == 0 else { return 0 }
            try Census.Conformances.Record.where { $0.repository.eq(repository) }.delete().execute(connection)
            try Census.Conformances.Answer.Record.where { $0.repository.eq(repository) }.delete().execute(connection)
            try Census.Conformances.Record.insert { held }.execute(connection)
            let rows = conformances.answers.enumerated().map {
                Census.Conformances.Answer.Record($0.element, of: conformances.repository, at: Cardinal(UInt($0.offset)))
            }
            var start = rows.startIndex
            while start < rows.endIndex {
                let end = min(start + batch, rows.endIndex)
                try Census.Conformances.Answer.Record.insert { Swift.Array(rows[start..<end]) }.execute(connection)
                start = end
            }
            return Cardinal(UInt(rows.count))
        }

        public func conformances(repository: Census.Repository.ID) async throws(ISO.`9075`.Error) -> Census.Conformances? {
            try await database.read { connection throws(ISO.`9075`.Error) -> Census.Conformances? in
                try Self.conformances(repository: repository, on: connection)
            }
        }

        public static func conformances(
            repository: Census.Repository.ID,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Conformances? {
            let key = repository.underlying.lowercased()
            let rows = try Census.Conformances.Record.where { $0.repository.eq(key) }.fetch.all(connection)
            guard let held = rows.first, let head = Git.Object.ID(rawValue: held.head),
                let state = Census.Check.State(rawValue: held.state)
            else { return nil }
            let answers = try Census.Conformances.Answer.Record.where { $0.repository.eq(key) }
                .order(by: \.ordinal)
                .fetch.all(connection)
                .map(Census.Conformances.Answer.init)
            return Census.Conformances(
                repository: repository,
                head: head,
                platform: held.platform,
                run: held.run,
                at: held.at,
                state: state,
                types: Cardinal(UInt(max(0, held.types))),
                answers: answers
            )
        }
    }

    extension Census.Store {
        public func record(_ unused: Census.Unused) async throws(ISO.`9075`.Error) -> Cardinal {
            try await database.write { connection throws(ISO.`9075`.Error) in try Self.record(unused, on: connection) }
        }

        public static func record(
            _ unused: Census.Unused,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Cardinal {
            let held = Census.Unused.Record(unused)
            let repository = held.repository
            let later = try Census.Unused.Record.where { $0.repository.eq(repository) && $0.at.gt(held.at) }.fetch.count(connection)
            guard later == 0 else { return 0 }
            try Census.Unused.Record.where { $0.repository.eq(repository) }.delete().execute(connection)
            try Census.Unused.Symbol.Record.where { $0.repository.eq(repository) }.delete().execute(connection)
            try Census.Unused.Record.insert { held }.execute(connection)
            let rows = unused.symbols.enumerated().map {
                Census.Unused.Symbol.Record($0.element, of: unused.repository, at: Cardinal(UInt($0.offset)))
            }
            var start = rows.startIndex
            while start < rows.endIndex {
                let end = min(start + batch, rows.endIndex)
                try Census.Unused.Symbol.Record.insert { Swift.Array(rows[start..<end]) }.execute(connection)
                start = end
            }
            return Cardinal(UInt(rows.count))
        }

        public func unused(repository: Census.Repository.ID) async throws(ISO.`9075`.Error) -> Census.Unused? {
            try await database.read { connection throws(ISO.`9075`.Error) -> Census.Unused? in
                try Self.unused(repository: repository, on: connection)
            }
        }

        public static func unused(
            repository: Census.Repository.ID,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Unused? {
            let key = repository.underlying.lowercased()
            let rows = try Census.Unused.Record.where { $0.repository.eq(key) }.fetch.all(connection)
            guard let held = rows.first, let head = Git.Object.ID(rawValue: held.head) else { return nil }
            let symbols = try Census.Unused.Symbol.Record.where { $0.repository.eq(key) }
                .order(by: \.ordinal)
                .fetch.all(connection)
                .map(Census.Unused.Symbol.init)
            return Census.Unused(
                repository: repository,
                head: head,
                platform: held.platform,
                run: held.run,
                at: held.at,
                dependents: held.dependents.isEmpty ? [] : held.dependents.split(separator: "\n").map(Swift.String.init),
                symbols: symbols
            )
        }
    }

    extension Census.Store {

        static func track(
            _ tracked: [Tracked],
            at: Time.Instant,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            for revision in tracked {
                try proceed()
                var held: [Swift.String: Census.Declaration.Layout] = [:]
                for row in try Census.Declaration.Layout.where({ $0.repository.eq(revision.repository) }).fetch.all(connection) {
                    held[key(row.package, row.path, row.requirements)] = row
                }
                var kept: [Swift.String: Census.Declaration.Layout] = [:]
                for declaration in revision.declarations {
                    let named = key(declaration.package, declaration.path, declaration.requirements)
                    guard kept[named] == nil else { continue }
                    kept[named] = next(held[named], declaration, repository: revision.repository, head: revision.head, at: at)
                }
                try #sql(
                    """
                    DELETE FROM \(Census.Declaration.Layout.self) WHERE "repository" = \(bind: revision.repository)
                    """,
                    as: Void.self
                )
                .execute(connection)
                try insert(kept.values.sorted { $0.path.utf8.lexicographicallyPrecedes($1.path.utf8) }, on: connection)
            }
        }

        static func key(_ package: Swift.String, _ path: Swift.String, _ requirements: Swift.String) -> Swift.String {
            "\(package)\u{0}\(path)\u{0}\(requirements)"
        }

        static func next(
            _ held: Census.Declaration.Layout?,
            _ declaration: Census.Declaration.Record,
            repository: Swift.String,
            head: Swift.String,
            at: Time.Instant
        ) -> Census.Declaration.Layout {
            func layout(_ layout: Swift.String, frozen: Swift.Bool, heads: Swift.Int, since: Time.Instant) -> Census.Declaration.Layout {
                .init(
                    repository: repository,
                    package: declaration.package,
                    path: declaration.path,
                    requirements: declaration.requirements,
                    layout: layout,
                    isFrozen: frozen,
                    head: head,
                    heads: Cardinal(UInt(max(0, heads))),
                    since: since
                )
            }
            guard let held else { return layout(declaration.layout, frozen: declaration.isFrozen, heads: 1, since: at) }
            if held.layout == declaration.layout {
                let heads = held.head == head ? held.heads : held.heads + 1
                return layout(held.layout, frozen: declaration.isFrozen, heads: heads, since: held.since)
            }
            if held.isFrozen && declaration.isFrozen {
                return layout(held.layout, frozen: true, heads: held.heads, since: held.since)
            }
            return layout(declaration.layout, frozen: declaration.isFrozen, heads: 1, since: at)
        }
    }
#endif
