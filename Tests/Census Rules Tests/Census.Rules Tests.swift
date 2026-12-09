#if Store && Rules
    import Census
    import Census_Rules
    import Census_Store
    import Census_Test_Support
    import SQLite
    import Testing

    /// The rules' laws are `Census.Laws.Case.all`, so that the server leaf asks the same of its production engine.
    @Suite(.timeLimit(.minutes(1))) struct `Census.Rules Tests` {
        @Test(arguments: Census.Laws.Case.all)
        func `the rules keep each law on SQLite`(_ law: Census.Laws.Case) async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            #expect(try await Census.Laws.violations(of: law, on: database) == [])
            #expect(try await Census.Store(database).runs() == [])
        }

        @Test func `no run, no findings`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            #expect(try await Census.Rules(database).findings() == [])
        }

        @Test func `ingesting derives catalogue and findings matching live evaluation`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            let ingestion = try await store.ingest(.unsound)
            let derived = try await database.read { connection in
                try Census.Rules<SQLite.Database>.isDerived(ingestion.run, on: connection)
            }
            #expect(derived)
            let rules = Census.Rules(database)
            let derivedCatalogue = try await rules.catalogue(in: ingestion.run)
            let derivedWork = try await rules.work(in: ingestion.run)
            let firstEntry = try #require(derivedCatalogue.entries.first)
            #expect(try await rules.entry(of: firstEntry.repository, in: ingestion.run) == firstEntry)
            try await database.write { connection in
                try Census.Rules<SQLite.Database>.clearDerived(on: connection)
            }
            let liveCatalogue = try await rules.catalogue(in: ingestion.run)
            let liveWork = try await rules.work(in: ingestion.run)
            #expect(derivedCatalogue == liveCatalogue)
            #expect(derivedWork.findings == liveWork.findings)
            #expect(derivedWork.depths == liveWork.depths)
        }
    }
#endif
