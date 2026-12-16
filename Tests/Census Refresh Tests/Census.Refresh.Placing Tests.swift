#if Refresh && Rules
    import Census
    import Census_Inventory
    import Census_Rules
    import Census_SQL
    import Census_Store
    import Census_Test_Support
    import GitHub
    import ISO_9075_Call_Level_Interface
    import JSON
    import SQL
    import SQLite
    import Synchronization
    import Testing
    import Time

    @testable import Census_Refresh

    @Suite(.timeLimit(.minutes(1))) struct `Census.Refresh.Placing Tests` {
        final class Derivations: Sendable {
            let count = Atomic<Int>(0)
            func hear(_ line: Swift.String) {
                if line.contains("was derived") { count.add(1, ordering: .relaxed) }
            }
            var total: Int { count.load(ordering: .relaxed) }
        }

        static func derived(settling: Swift.Duration) async throws -> (SQLite.Database, Census.Refresh, Derivations) {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            _ = try await Census.Refresh.store(`Census.Refresh Tests`.fleet, joining: .latest, within: nil, keeping: 100, holding: 2_000, on: database)
            _ = try await Census.Store(database).place(listing(described: "First."))
            _ = try await Census.Store(database).derive()
            let derivations = Derivations()
            let refresh = Census.Refresh(
                database: database,
                source: `Census.Refresh Tests`.source(),
                settling: settling,
                clock: ContinuousClock(),
                now: { .init(secondsSinceUnixEpoch: 1_800_000_000) },
                say: { derivations.hear($0) }
            )
            return (database, refresh, derivations)
        }

        static func listing(described description: Swift.String, at seconds: Int64 = 1_800_000_000) -> Census.Placement.Listing {
            var names: Swift.Set<Swift.String> = []
            for revision in `Census.Refresh Tests`.fleet.revisions { names.insert(revision.revision.repository.id.underlying) }
            var placements: [Census.Placement] = []
            for name in names.sorted() {
                guard let slug = GitHub.Repository.Slug(name) else { continue }
                placements.append(Census.Placement(repository: slug, visibility: .public, archived: false, description: description))
            }
            return .init(
                owners: ["stack"],
                placements: placements,
                at: Time.Instant(secondsSinceUnixEpoch: seconds)
            )
        }

        static func bytes(_ listing: Census.Placement.Listing) -> [Swift.UInt8] {
            Swift.Array(JSON(listing).serialize().utf8)
        }

        struct Stored: Equatable {
            let placements: [Census.Placement.Record]
            let derived: [Census.Run.Derived]
            let unsettled: [Census.Run.Unsettled]
            let latest: Census.Run.ID?
            let catalogue: Int
            let findings: Int
        }

        static func stored(in database: SQLite.Database) async throws -> Stored {
            try await database.read { connection throws(ISO.`9075`.Error) in
                Stored(
                    placements: try Census.Placement.Record.fetch.all(connection),
                    derived: try Census.Run.Derived.fetch.all(connection),
                    unsettled: try Census.Run.Unsettled.fetch.all(connection),
                    latest: try Census.Query.Latest().run(connection),
                    catalogue: try Census.Catalogue.Record.fetch.all(connection).count,
                    findings: try Census.Finding.Stored.fetch.all(connection).count
                )
            }
        }

        static func rows(in database: SQLite.Database) async throws -> (catalogue: Int, findings: Int) {
            try await database.read { connection throws(ISO.`9075`.Error) in
                (try Census.Catalogue.Record.fetch.all(connection).count, try Census.Finding.Stored.fetch.all(connection).count)
            }
        }

        @Test func `a placement post answers before a derived row is cleared, and the rows are right once the run is derived`() async throws {
            let (database, refresh, _) = try await Self.derived(settling: .seconds(1))
            let before = try await Self.rows(in: database)
            #expect(before.catalogue > 0)
            _ = try await refresh.placed(Self.bytes(Self.listing(described: "Second.")))
            let answered = try await Self.rows(in: database)
            #expect(answered.catalogue == before.catalogue)
            #expect(answered.findings == before.findings)
            await refresh.deriving?.value
            let run = try #require(try await database.read { connection in try Census.Query.Latest().run(connection) })
            #expect(try await database.read { connection in try Census.Query.Derived(run).run(connection) })
            let derived = try await Census.Rules(database).work(in: run)
            let catalogue = try await Census.Rules(database).catalogue(in: run)
            try await database.write { connection in try Census.Query.Clearing().run(connection) }
            #expect(try await Census.Rules(database).work(in: run).findings == derived.findings)
            #expect(try await Census.Rules(database).catalogue(in: run) == catalogue)
        }

        @Test func `ten placement posts in a row derive the run at most twice`() async throws {
            let (_, refresh, derivations) = try await Self.derived(settling: .milliseconds(500))
            for post in 0..<10 {
                _ = try await refresh.placed(Self.bytes(Self.listing(described: "Post \(post).", at: 1_800_000_000 + Int64(post))))
            }
            await refresh.deriving?.value
            #expect(derivations.total >= 1)
            #expect(derivations.total <= 2)
        }

        @Test func `a reader is shown the latest derived run while a newer run waits to be derived`() async throws {
            let (database, _, _) = try await Self.derived(settling: .zero)
            let derived = try #require(try await database.read { connection in try Census.Query.Latest().run(connection) })
            _ = try await Census.Refresh.store(`Census.Refresh Tests`.fleet, joining: .never, within: nil, keeping: 100, holding: 2_000, on: database)
            let waiting = try #require(try await database.read { connection in try Census.Query.Latest().run(connection) })
            #expect(waiting != derived)
            #expect(try await database.read { connection in try Census.Query.Shown().run(connection) } == derived)
            #expect(try await Census.Rules(database).catalogue(in: nil) == Census.Rules(database).catalogue(in: derived))
        }

        @Test func `a reader is shown the latest run's derived rows while a changed placement waits to be derived`() async throws {
            let (database, refresh, _) = try await Self.derived(settling: .seconds(30))
            _ = try await Census.Refresh.store(`Census.Refresh Tests`.fleet, joining: .never, within: nil, keeping: 100, holding: 2_000, on: database)
            _ = try await Census.Store(database).derive()
            let latest = try #require(try await database.read { connection in try Census.Query.Latest().run(connection) })
            let before = try await Census.Rules(database).catalogue(in: latest)
            _ = try await refresh.placed(Self.bytes(Self.listing(described: "Changed.")))
            #expect(try await database.read { connection in try Census.Query.Shown().run(connection) } == latest)
            #expect(try await Census.Rules(database).catalogue(in: nil) == before)
            #expect(try await Census.Store(database).derive() == latest)
            #expect(try await Census.Rules(database).catalogue(in: nil) != before)
        }

        @Test func `a placement post equal to the one before derives nothing`() async throws {
            let (database, refresh, derivations) = try await Self.derived(settling: .zero)
            let run = try #require(try await database.read { connection in try Census.Query.Latest().run(connection) })
            _ = try await refresh.placed(Self.bytes(Self.listing(described: "First.", at: 1_800_000_100)))
            #expect(try await database.read { connection in try Census.Query.Derived(run).run(connection) })
            await refresh.deriving?.value
            #expect(derivations.total == 0)
        }

        @Test func `a placement post equal to the one before writes nothing`() async throws {
            let (database, refresh, _) = try await Self.derived(settling: .zero)
            let before = try await Self.stored(in: database)
            _ = try await refresh.placed(Self.bytes(Self.listing(described: "First.", at: 1_800_000_100)))
            await refresh.deriving?.value
            #expect(try await Self.stored(in: database) == before)
        }

        @Test func `a census_state call answers before a derived row is cleared, and derives the run once`() async throws {
            let (database, refresh, derivations) = try await Self.derived(settling: .milliseconds(500))
            let run = try #require(try await database.read { connection in try Census.Query.Latest().run(connection) })
            let before = try await Self.stored(in: database)
            let slug = try #require(Self.listing(described: "First.").placements.first?.repository)
            let stated = try await refresh.state([(slug, .init(.init(class: .atom, role: "Stated.")))], at: .init(secondsSinceUnixEpoch: 1_800_000_200))
            #expect(stated == .success(1))
            let answered = try await Self.stored(in: database)
            #expect(answered.derived == before.derived)
            #expect(answered.catalogue == before.catalogue)
            #expect(answered.findings == before.findings)
            #expect(answered.unsettled == [Census.Run.Unsettled(run: run)])
            await refresh.deriving?.value
            #expect(derivations.total == 1)
            #expect(try await Self.stored(in: database).unsettled.isEmpty)
            #expect(try await database.read { connection in try Census.Query.Derived(run).run(connection) })
            #expect(try await Census.Store(database).placements(repository: .init(slug.description)).first?.statement.role == "Stated.")
        }
    }
#endif
