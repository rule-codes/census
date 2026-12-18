#if Site && MCP && ISO_9075
    import Census
    import Census_Inventory
    import Census_MCP
    import Census_Pages
    import Census_Store
    import Census_Test_Support
    import GitHub
    import JSON
    import MCP
    import SQLite
    import Testing
    import Time

    extension `Census.Site Tests` {
        @Suite(.timeLimit(.minutes(1))) struct Loosenings {
            @Test func `a sweep's loosened test expectation is recorded and the tool lists it with its commit and whether it is named`() async throws {
                let database = try SQLite.Database()
                let store = Census.Store(database)
                try await store.install()
                _ = try await store.place(
                    .init(
                        owners: ["stack"],
                        placements: [.init(repository: .init("stack/alpha")!, visibility: .public, archived: false, statement: .init(class: .atom))],
                        at: .init(secondsSinceUnixEpoch: 1_000)
                    )
                )
                let commit = "00000000000000000000000000000000000000c1"
                let finding = try JSON.parse(
                    #"{"name": "alpha", "owner": "stack", "commit": "\#(commit)", "file": "Tests/Alpha Tests/Alpha Tests.swift", "line": 12, "kind": "expectation", "test": "adds", "named": false}"#
                )
                let work = Census.Sweep.Work(
                    platform: "linux",
                    run: "https://invented.example/runs/9",
                    started: "2026-01-02T03:00:00Z",
                    finished: "2026-01-02T04:00:00Z",
                    rule: "",
                    plan: .object([]),
                    heads: [],
                    results: [],
                    timings: [],
                    toolchains: [],
                    jobs: [],
                    lint: [],
                    expectations: [finding]
                )
                let record = JSON(record: work)
                let sweep = try Census.Sweep(parsing: Array(record.serialize().utf8), organization: "stack")
                #expect(sweep.loosenings.map(\.repository) == ["stack/alpha"])
                _ = try await store.record(sweep)

                let server = Census.MCP.server(Census.Pages(database), version: "invented")
                let tool = try #require(server.tools.first { $0.definition.name == "census_loosenings" })
                let answer = try await Census.MCP.answer(.loosenings(.init(repository: nil)), from: Census.Pages(database))
                let listed = answer["loosenings"].array ?? []
                #expect(listed.count == 1)
                #expect(String(listed.first?["repository"] ?? .null) == "stack/alpha")
                #expect(String(listed.first?["commit"] ?? .null) == commit)
                #expect(listed.first?["named"] == .bool(false))
                let result = String(describing: await tool.call(.object([])))
                #expect(result.contains(commit))
            }
        }
    }
#endif
