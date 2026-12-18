#if Site && MCP && ISO_9075
    import Census
    import Census_API
    import Census_Inventory
    import Census_MCP
    import Census_Pages
    import Census_Routing
    import Census_Site
    import Census_Store
    import Census_Test_Support
    import Git
    import Path
    import GitHub
    import IETF_RFC_9110
    import JSON
    import MCP
    import SQLite
    import Testing
    import Time

    extension `Census.Site Tests` {
        @Suite(.timeLimit(.minutes(1))) struct Private {
            static let open: Census.Repository.ID = "stack/open-plain"
            static let closed: Census.Repository.ID = "stack/hush-mint"
            static let name = "hush-mint"
            static let runner = "stack/quiet-runner"

            static func database() async throws -> SQLite.Database {
                let database = try SQLite.Database()
                let store = Census.Store(database)
                try await store.install()
                let open = Census.Revision.Facts.invented(
                    organization: "stack",
                    name: "open-plain",
                    products: ["Open Plain"],
                    targets: ["Open Plain"],
                    types: ["Plain"]
                )
                let closed = Census.Revision.Facts.invented(
                    organization: "stack",
                    name: "hush-mint",
                    dependencies: [.init("stack/open-plain")!],
                    products: ["Hush Mint"],
                    targets: ["Hush Mint"],
                    types: ["Mint"]
                )
                _ = try await store.ingest(.init(name: "fleet", at: .init(secondsSinceUnixEpoch: 1_000), revisions: [open, closed]))
                _ = try await store.place(
                    .init(
                        owners: ["stack"],
                        placements: [
                            .init(repository: .init("stack/open-plain")!, visibility: .public, archived: false, statement: .init(class: .atom)),
                            .init(repository: .init("stack/hush-mint")!, visibility: .private, archived: false, statement: .init(class: .atom)),
                            .init(repository: .init(Self.runner)!, visibility: .private, archived: false, statement: .init()),
                        ],
                        at: .init(secondsSinceUnixEpoch: 1_000)
                    )
                )
                _ = try await store.record(
                    .invented(
                        at: 2_000,
                        checks: [(Self.open, .invented(1), .green), (Self.closed, .invented(1), .red)],
                        lint: [(Self.open, .invented(1), .swiftLinter, 1), (Self.closed, .invented(1), .swiftLinter, 3)]
                    )
                )
                _ = try await store.record(
                    .init(
                        kind: .linux,
                        run: "https://invented.example/runs/3",
                        at: .init(secondsSinceUnixEpoch: 3_000),
                        results: [],
                        lint: [],
                        loosenings: [Self.open, Self.closed].map {
                            .init(
                                repository: $0,
                                commit: .invented(3),
                                file: "Tests/Plain Tests/Plain Tests.swift",
                                line: 2,
                                kind: "expectation",
                                test: "holds",
                                named: false,
                                run: "https://invented.example/runs/3",
                                at: .init(secondsSinceUnixEpoch: 3_000)
                            )
                        }
                    )
                )
                _ = try await store.record(
                    .init(
                        kind: .linux,
                        run: "https://github.com/\(Self.runner)/actions/runs/4",
                        at: .init(secondsSinceUnixEpoch: 4_000),
                        results: [],
                        lint: []
                    )
                )
                _ = try await store.derive()
                return database
            }

            static func addresses(_ repository: Census.Repository.ID) -> [String] {
                let pages: [Census.Pages.Page] = [
                    .worklist(nil),
                    .repository(repository, nil),
                    .findings(nil, nil),
                    .runs,
                    .checks(nil, nil, nil),
                    .checks(repository, nil, nil),
                    .checks(nil, nil, .red),
                    .lint(nil, nil),
                    .lint(repository, nil),
                    .rules(nil, nil, nil),
                    .rules(repository, nil, nil),
                    .sweeps(nil, nil, nil),
                    .harness(nil, nil),
                    .loosenings(nil),
                    .loosenings(repository),
                    .traits(repository, nil),
                    .burden(nil, nil),
                    .burden(repository, nil),
                    .counts(nil),
                    .ready(nil),
                    .ready(repository),
                    .placement(nil),
                    .placement("stack"),
                    .thinning(nil, nil),
                    .shapes(nil, nil),
                    .locks(nil, nil),
                    .namesakes(nil, nil),
                    .settled(nil, nil),
                    .roles(nil, nil),
                    .results(repository, nil, nil),
                    .days(repository, nil),
                    .catalogue(nil, nil, .init()),
                    .entry(repository),
                    .interface(repository),
                    .coverage(repository),
                    .conformances(repository),
                    .unused(repository),
                    .status,
                ]
                return pages.map(\.address) + pages.map(\.copy)
            }

            @Test func `no public page, copy or tool names a private repository`() async throws {
                let database = try await Self.database()
                let pages = Census.Pages(database)
                let site = Census.Site(pages: pages)
                var answered = 0
                for address in Self.addresses(Self.open) + Self.addresses(Self.closed) {
                    let answer = await `Census.Site Tests`.get(address, from: site)
                    if answer?.status == .ok { answered += 1 }
                    #expect(!`Census.Site Tests`.text(answer).lowercased().contains(Self.name), "\(address)")
                }
                #expect(answered > 40)
                for address in Self.addresses(Self.closed) where address.contains(Self.name) {
                    #expect(await `Census.Site Tests`.get(address, from: site)?.status != .ok, "\(address)")
                }
                let server = Census.MCP.server(pages, version: "invented")
                let arguments: [JSON] = [
                    .object([]),
                    .object([("repository", .string(Self.open.underlying))]),
                    .object([("repository", .string(Self.closed.underlying))]),
                    .object([("atom", .string(Self.closed.underlying))]),
                    .object([("owner", .string("stack"))]),
                ]
                for tool in server.tools {
                    for argument in arguments {
                        let result = String(describing: await tool.call(argument))
                        #expect(!result.lowercased().contains(Self.name), "\(tool.definition.name) \(argument.serialize())")
                    }
                }
            }

            @Test func `a sweep that ran in a private repository is on no public page`() async throws {
                let database = try await Self.database()
                let site = Census.Site(pages: Census.Pages(database))
                for page in [Census.Pages.Page.sweeps(nil, nil, nil), .sweeps(.linux, nil, nil)] {
                    for address in [page.address, page.copy] {
                        let answer = await `Census.Site Tests`.get(address, from: site)
                        #expect(answer?.status == .ok, "\(address)")
                        #expect(!`Census.Site Tests`.text(answer).contains("quiet-runner"), "\(address)")
                    }
                }
                let all = Census.Site(pages: Census.Pages(database, showing: [.public, .private, .internal]))
                let copy = `Census.Site Tests`.text(await `Census.Site Tests`.get(Census.Pages.Page.sweeps(nil, nil, nil).copy, from: all))
                #expect(copy.contains("quiet-runner"))
            }

            @Test func `a public package's page neither counts nor names a private user`() async throws {
                let database = try await Self.database()
                let pages = Census.Pages(database)
                let entry = try await pages.entry(repository: Self.open)
                #expect(entry.taken.isEmpty)
                let all = try await Census.Pages(database, showing: [.public, .private, .internal]).entry(repository: Self.open)
                #expect(all.taken == [Self.closed])
                let site = Census.Site(pages: pages)
                for address in [Census.Pages.Page.entry(Self.open).address, Census.Pages.Page.entry(Self.open).copy] {
                    let page = `Census.Site Tests`.text(await `Census.Site Tests`.get(address, from: site))
                    #expect(page.contains("open-plain"))
                    #expect(!page.lowercased().contains(Self.name))
                }
                #expect(Int(clamping: try await pages.status().packages) == 1)
                #expect(try await pages.checks(repository: nil, kind: nil, state: nil).map(\.repository) == [Self.open])
            }

            @Test func `the signed-in checks tool answers a private repository's red check`() async throws {
                let database = try await Self.database()
                let signed = Census.Pages(database, showing: [.public, .private, .internal])
                let checks = try await signed.checks(repository: Self.closed, kind: nil, state: nil)
                #expect(checks.map(\.state) == [.red])
                let call = Census.Pages.Call.checks(.init(repository: Self.closed, kind: nil, state: nil))
                #expect(try await Census.MCP.answer(call, from: signed) == JSON(checks: checks))
                let server = Census.MCP.server(signed, version: "invented")
                let tool = try #require(server.tools.first { $0.definition.name == "census_checks" })
                let result = String(describing: await tool.call(.object([("repository", .string(Self.closed.underlying))])))
                #expect(result.contains(Self.name) && result.contains("red"))
                await #expect(throws: Census.Absence.notFound) { try await Census.MCP.answer(call, from: Census.Pages(database)) }
            }
        }
    }
#endif
