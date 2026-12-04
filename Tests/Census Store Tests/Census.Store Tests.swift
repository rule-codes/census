#if Store && Rules
    import Cardinal
    import Census
    import Census_SQL
    import Census_Store
    import Census_Test_Support
    import GitHub
    import Package
    import Package_Manager_Model
    import Path
    import SQL
    import SQL_Macros
    import SQLite
    import Tagged
    import Testing
    import Text
    import Time
    import Version

    @Suite(.timeLimit(.minutes(1))) struct `Census.Store Tests` {
        @Test func `the store and its rules keep their laws on SQLite`() async throws {
            let violations = try await Census.Laws.violations(of: try SQLite.Database())
            #expect(violations == [])
        }

        @Test func `two revisions of one repository in a reading are both stored`() async throws {
            let store = Census.Store(try SQLite.Database())
            try await store.install()
            let reading = Census.Run.Reading(
                name: "both",
                at: .init(secondsSinceUnixEpoch: 0),
                revisions: [Census.Run.Reading.sound.revisions[0], Census.Run.Reading.unsound.revisions[0]]
            )
            #expect(try await store.ingest(reading) == .init(run: 1, stored: 2, known: 0))
            #expect(try await store.ingest(reading) == .init(run: 2, stored: 0, known: 2))
            #expect(try await store.runs() == [.init(id: 1, name: "both", at: .init(secondsSinceUnixEpoch: 0)), .init(id: 2, name: "both", at: .init(secondsSinceUnixEpoch: 0))])
        }

        @Test func `the organizations a revision governs are stored in the order it states them`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            var control = Census.Revision.Facts.governing("swift-institute", layer: .control)
            control.metadata.governs = ["swift-molecules", "swift-atoms"]
            let reading = Census.Run.Reading(
                name: "governed",
                at: .init(secondsSinceUnixEpoch: 0),
                revisions: [control, .governing("swift-atoms", layer: .atoms)]
            )
            _ = try await store.ingest(reading)
            let rows = try await database.read { connection in try Census.Revision.Governed.fetch.all(connection) }
            #expect(rows.map(\.organization) == ["swift-molecules", "swift-atoms"])
            #expect(rows.map(\.place) == [0, 1])
            #expect(Set(rows.map(\.revision)).count == 1)
        }

        @Test func `a list is stored as a JSON array, which keeps a comma or a newline its items hold`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            var reading = Census.Run.Reading.sound
            reading.revisions[0].products.append(
                .init(package: "swift-atoms/swift-alpha", name: "Listed", targets: ["Alpha, Beta", "Gamma\nDelta"])
            )
            _ = try await store.ingest(reading)
            let rows = try await database.read { connection in
                try Census.Product.Record.where { $0.name.eq("Listed") }.fetch.all(connection)
            }
            #expect(rows.map(\.targets) == [#"["Alpha, Beta","Gamma\nDelta"]"#])
        }

        @Test func `of a revision's sources the store keeps its public declarations and each target's public members`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            var reading = Census.Run.Reading.sound
            var facts = reading.revisions[0]
            let target = try #require(facts.targets.first)
            facts.declarations.append(
                .init(package: target.package, target: target.name, path: "Hidden", access: .internal, file: "Sources/Hidden.swift")
            )
            for access in [Census.Access.public, .public, .internal] {
                facts.members.append(
                    .init(package: target.package, target: target.name, owner: "Alpha", name: "member", access: access, file: "Sources/Alpha.swift")
                )
            }
            reading.revisions[0] = facts
            _ = try await store.ingest(reading)
            let (paths, counts) = try await database.read { connection in
                (
                    try Census.Declaration.Record
                        .where { $0.package.eq(target.package.underlying) && $0.target.eq(target.name.underlying) }
                        .fetch.all(connection).map(\.path),
                    try Census.Target.Record
                        .where { $0.package.eq(target.package.underlying) && $0.name.eq(target.name.underlying) }
                        .fetch.all(connection).map(\.members)
                )
            }
            let mine = { (package: Census.Package.ID, name: Package::Target.Name) in package == target.package && name == target.name }
            let declared = facts.declarations.filter { mine($0.package, $0.target) && $0.access == .public }
            #expect(paths.sorted() == declared.map(\.path.description).sorted())
            #expect(!paths.contains("Hidden"))
            #expect(counts == [facts.members.filter { mine($0.package, $0.target) && $0.access == .public }.count])
        }

        @Test func `a revision read by another reader version is read again`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            let sound = Census.Run.Reading.sound
            let count = Cardinal(UInt(sound.revisions.count))
            #expect(try await store.ingest(sound) == .init(run: 1, stored: count, known: 0))
            try await database.write { connection in
                try #sql(#"UPDATE "repositoryRevisions" SET "reader" = "reader" - 1"#, as: Void.self).execute(connection)
            }
            #expect(try await store.ingest(sound) == .init(run: 2, stored: count, known: 0))
            #expect(try await store.ingest(sound) == .init(run: 3, stored: 0, known: count))
        }
    }
#endif
