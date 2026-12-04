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
    }
#endif
