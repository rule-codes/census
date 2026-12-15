#if Site && MCP && ISO_9075
    import Census
    import Census_API
    import Census_Inventory
    import Census_MCP
    import Census_Pages
    import Census_Site
    import Census_Store
    import Census_Test_Support
    import Git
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
                _ = try await store.derive()
                return database
            }

            static func addresses(_ repository: Census.Repository.ID) -> [String] {
                let forms: [Census.Pages.Form] = [.page, .json]
                return forms.flatMap { form in
                    [
                        Census.Pages.address(worklist: nil, form: form),
                        Census.Pages.address(worklist: repository, form: form),
                        Census.Pages.address(findings: nil, form: form),
                        Census.Pages.address(runs: form),
                        Census.Pages.address(checks: nil, form: form),
                        Census.Pages.address(checks: repository, form: form),
                        Census.Pages.address(checks: nil, state: .red, form: form),
                        Census.Pages.address(lint: nil, form: form),
                        Census.Pages.address(lint: repository, form: form),
                        Census.Pages.address(rules: nil, form: form),
                        Census.Pages.address(rules: repository, form: form),
                        Census.Pages.address(sweeps: nil, form: form),
                        Census.Pages.address(harness: nil, form: form),
                        Census.Pages.address(traits: repository, form: form),
                        Census.Pages.address(burden: nil, form: form),
                        Census.Pages.address(burden: repository, form: form),
                        Census.Pages.address(counts: nil, form: form),
                        Census.Pages.address(ready: nil, form: form),
                        Census.Pages.address(ready: repository, form: form),
                        Census.Pages.address(placement: nil, form: form),
                        Census.Pages.address(placement: "stack", form: form),
                        Census.Pages.address(thinning: nil, form: form),
                        Census.Pages.address(shapes: nil, form: form),
                        Census.Pages.address(locks: nil, form: form),
                        Census.Pages.address(namesakes: nil, form: form),
                        Census.Pages.address(settled: nil, form: form),
                        Census.Pages.address(roles: nil, form: form),
                        Census.Pages.address(results: repository, form: form),
                        Census.Pages.address(days: repository, form: form),
                        Census.Pages.address(catalogue: nil, form: form),
                        Census.Pages.address(entry: repository, form: form),
                        Census.Pages.address(interface: repository, form: form),
                        Census.Pages.address(coverage: repository, form: form),
                        Census.Pages.address(conformances: repository, form: form),
                        Census.Pages.address(unused: repository, form: form),
                        Census.Pages.address(status: form),
                    ]
                }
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

            @Test func `a public package's page neither counts nor names a private user`() async throws {
                let database = try await Self.database()
                let pages = Census.Pages(database)
                let entry = try await pages.entry(repository: Self.open)
                #expect(entry.taken.isEmpty)
                let all = try await Census.Pages(database, showing: [.public, .private, .internal]).entry(repository: Self.open)
                #expect(all.taken == [Self.closed])
                let site = Census.Site(pages: pages)
                for form in [Census.Pages.Form.page, .json] {
                    let page = `Census.Site Tests`.text(await `Census.Site Tests`.get(Census.Pages.address(entry: Self.open, form: form), from: site))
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
