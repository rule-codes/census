#if Site && MCP && ISO_9075
    import Byte
    import Cardinal
    import Census
    import Census_API
    import Census_HTML
    import Census_Inventory
    import Census_MCP
    import Census_Pages
    import Census_Routing
    import Census_Site
    import Census_Store
    import Census_Test_Support
    import Git
    import GitHub
    import HTML_CSS
    import HTML_Site
    import JSON
    import MCP
    import Operation
    import IETF_RFC_9110
    import SQLite
    import Tagged
    import Testing
    import Time

    @Suite(.timeLimit(.minutes(1))) struct `Census.Site Tests` {
        static func site(hiding hidden: Set<Census.Repository.ID> = []) async throws -> (Census.Site, Census.Pages) {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            _ = try await store.ingest(.unsound)
            let pages = try await `Census.Site Tests`.pages(database, hiding: hidden)
            return (Census.Site(pages: pages), pages)
        }

        static func pages(
            _ database: SQLite.Database,
            hiding hidden: Set<Census.Repository.ID> = [],
            now: (@Sendable () -> Time.Instant)? = nil
        ) async throws -> Census.Pages {
            try await Census.Store(database).place(holding: hidden)
            return Census.Pages(database, now: now)
        }

        static func get(_ address: String, from site: Census.Site) async -> Census.Site.Answer? {
            await site.answer(IETF.RFC.`9110`.Message.Request<[Byte]>(method: .get, target: .init(unchecked: address)))
        }

        static func text(_ answer: Census.Site.Answer?) -> String {
            String(decoding: (answer?.content ?? []).map(\.bitPattern), as: UTF8.self)
        }

        @Test func `a page stands in the setting it is given, and one that names a signed-in person is stored nowhere`() async throws {
            let (site, _) = try await Self.site()
            let request = IETF.RFC.`9110`.Message.Request<[Byte]>(method: .get, target: .init(unchecked: "/repositories"))
            let own = await site.answer(request)
            #expect(Self.text(own).contains("<a class=\"site-mark\" href=\"/packages\">census</a>"))
            #expect(Self.text(own).contains("<main class=\"site-main site-wide\">"))
            #expect(own?.headers[.cacheControl].first?.rawValue == "public, max-age=60, stale-while-revalidate=300")
            var setting = HTML.Site.Setting(mark: .init("example", to: "/"), labels: Census.HTML.setting.frame.sidebar.labels)
            setting.frame.sidebar.rows = [.init(.init("Packages", to: "/packages"), glyph: HTML.Site.Glyph.side)]
            let guest = await site.answer(request, in: setting)
            #expect(Self.text(guest).contains("<a class=\"site-mark\" href=\"/\">example</a>"))
            #expect(Self.text(guest).contains("<a class=\"site-row site-on\" aria-current=\"page\" href=\"/packages\">"))
            #expect(Self.text(guest).contains("<nav class=\"site-chips\"><a aria-current=\"page\" href=\"/packages\">Packages</a>"))
            #expect(Self.text(guest).contains("<title>Work list · example</title>"))
            #expect(guest?.headers[.cacheControl].first?.rawValue == "public, max-age=60, stale-while-revalidate=300")
            setting.frame.sidebar.person = .member(.init(name: "Ada", account: .init("Account", to: "/account"), exit: .init("Sign out", action: "/sign-out")))
            let member = await site.answer(request, in: setting)
            #expect(Self.text(member).contains("<b>Ada</b>"))
            #expect(member?.headers[.cacheControl].first?.rawValue == "no-store")
        }

        @Test func `a library's page and copy say what it is, as stored with its revision, and what is said of its licence`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            var reading = Census.Run.Reading.unsound
            for index in reading.revisions.indices { reading.revisions[index].description = "An invented line." }
            _ = try await store.ingest(reading)
            let pages = try await `Census.Site Tests`.pages(database)
            let licence = Census.Catalogue.Licence(text: "Free under an invented licence.", address: "/licence", label: "The licence")
            let site = Census.Site(pages: pages, licence: licence)
            let first = try #require(try await pages.catalogue(stated: nil, name: nil).entries.first)
            #expect(first.description == "An invented line.")
            let page = Self.text(await Self.get("/packages/\(first.repository.underlying)", from: site))
            #expect(page.contains("An invented line."))
            #expect(page.contains("Free under an invented licence. <a href=\"/licence\">The licence</a>."))
            #expect(Self.text(await Self.get("/packages", from: site)).contains("An invented line."))
            let copy = Self.text(await Self.get("/packages/\(first.repository.underlying).json", from: site))
            #expect(copy == JSON(first, licence: licence).serialize())
            #expect(copy.contains("\"description\":\"An invented line.\""))
            #expect(copy.contains("\"licence\":{\"text\":\"Free under an invented licence.\",\"address\":\"/licence\"}"))
            let (plain, _) = try await Self.site()
            #expect(!Self.text(await Self.get("/packages/\(first.repository.underlying)", from: plain)).contains("<h2>Licence</h2>"))
        }

        @Test func `placement description and platform filter chips update catalogue without re-ingest`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            var reading = Census.Run.Reading.unsound
            for index in reading.revisions.indices { reading.revisions[index].description = "Old revision line." }
            _ = try await store.ingest(reading)
            let pages = try await `Census.Site Tests`.pages(database)
            let site = Census.Site(pages: pages)
            let first = try #require(try await pages.catalogue(stated: nil, name: nil).entries.first)
            let slug = try #require(GitHub.Repository.Slug(first.repository.underlying))
            #expect(first.description == "Old revision line.")
            _ = try await store.state(
                [(slug, .init(class: first.class, platforms: ["apple"]))],
                placing: [.init(repository: slug, visibility: .public, archived: false, description: "Fresh placement line.")],
                at: .init(secondsSinceUnixEpoch: 10)
            )
            _ = try await store.derive()
            let updatedPage = Self.text(await Self.get("/packages", from: site))
            #expect(updatedPage.contains("Fresh placement line."))
            #expect(updatedPage.contains("Platform:"))
            #expect(updatedPage.contains("href=\"/packages?platform=embedded\""))
            let linuxJSON = Self.text(await Self.get("/packages.json?platform=linux", from: site))
            #expect(!linuxJSON.contains("\"repository\":\"\(first.repository.underlying)\""))
            let appleJSON = Self.text(await Self.get("/packages.json?platform=apple", from: site))
            #expect(appleJSON.contains("\"repository\":\"\(first.repository.underlying)\""))
            let badPlatform = await Self.get("/packages?platform=unknown", from: site)
            #expect(badPlatform == nil)
        }

        @Test func `a limit gives the MCP tools one sweep and one result of each kind`() async throws {
            let (_, pages) = try await Self.site()
            let sweeps = try await Census.MCP.answer(.sweeps(.init(kind: nil, sweep: nil, limit: 1)), from: pages)
            #expect(sweeps == JSON(sweeps: try await pages.sweeps(kind: nil, sweep: nil, limit: 1)))
            #expect(try await pages.sweeps(kind: nil, sweep: nil, limit: 1).sweeps.count <= 1)
            let results = try await pages.results(repository: "stack/buffer", kind: nil, limit: 1)
            #expect(Set(results.map(\.kind)).count == results.count)
        }

        @Test func `thinning is served as HTML, JSON and an MCP tool`() async throws {
            let (site, pages) = try await Self.site()
            let page = Self.text(await Self.get("/repositories/thinning", from: site))
            #expect(page.contains("<h1>Thinning</h1>"))
            #expect(page.contains("Top-heavy repositories"))
            #expect(page.contains("Repeated low-level imports"))
            let copy = Self.text(await Self.get("/repositories/thinning.json", from: site))
            #expect(copy == JSON(thinning: try await pages.thinning(run: nil, repository: nil)).serialize())
            let mcp = try await Census.MCP.answer(.thinning(.init(run: nil, repository: nil)), from: pages)
            #expect(mcp.serialize() == copy)
        }

        @Test func `shapes are served as HTML, JSON and an MCP tool`() async throws {
            let (site, pages) = try await Self.site()
            let page = Self.text(await Self.get("/repositories/shapes", from: site))
            #expect(page.contains("<h1>Shapes</h1>"))
            let copy = Self.text(await Self.get("/repositories/shapes.json", from: site))
            #expect(copy == JSON(shapes: try await pages.shapes(run: nil, repository: nil)).serialize())
            let mcp = try await Census.MCP.answer(.shapes(.init(run: nil, repository: nil)), from: pages)
            #expect(mcp.serialize() == copy)
        }

        @Test func `locks are served as HTML, JSON and an MCP tool`() async throws {
            let (site, pages) = try await Self.site()
            let page = Self.text(await Self.get("/repositories/locks", from: site))
            #expect(page.contains("<h1>Locks</h1>"))
            let copy = Self.text(await Self.get("/repositories/locks.json", from: site))
            #expect(copy == JSON(locks: try await pages.locks(run: nil, repository: nil)).serialize())
            let mcp = try await Census.MCP.answer(.locks(.init(run: nil, repository: nil)), from: pages)
            #expect(mcp.serialize() == copy)
        }

        @Test func `namesakes are served as HTML, JSON and an MCP tool`() async throws {
            let (site, pages) = try await Self.site()
            let page = Self.text(await Self.get("/repositories/namesakes", from: site))
            #expect(page.contains("<h1>Namesakes</h1>"))
            #expect(page.contains("By atom"))
            let copy = Self.text(await Self.get("/repositories/namesakes.json", from: site))
            #expect(copy == JSON(namesakes: try await pages.namesakes(run: nil, atom: nil)).serialize())
            let mcp = try await Census.MCP.answer(.namesakes(.init(run: nil, atom: nil)), from: pages)
            #expect(mcp.serialize() == copy)
        }

        @Test func `roles are served as HTML, JSON and an MCP tool`() async throws {
            let (site, pages) = try await Self.site()
            let page = Self.text(await Self.get("/repositories/roles", from: site))
            #expect(page.contains("<h1>Roles</h1>"))
            #expect(page.contains("What it is for"))
            let copy = Self.text(await Self.get("/repositories/roles.json", from: site))
            #expect(copy == JSON(roles: try await pages.roles(run: nil, role: nil)).serialize())
            let mcp = try await Census.MCP.answer(.roles(.init(run: nil, role: nil)), from: pages)
            #expect(mcp.serialize() == copy)
        }

        @Test func `the catalogue, a library and the status are pages, copies and tools; a hidden library is in none`() async throws {
            let (site, pages) = try await Self.site()
            let catalogue = try await pages.catalogue(stated: nil, name: nil)
            let first = try #require(catalogue.entries.first)
            #expect(Self.text(await Self.get("/packages.json", from: site)) == JSON(catalogue: catalogue).serialize())
            let page = Self.text(await Self.get("/packages", from: site))
            #expect(page.contains("<h1>Packages</h1>"))
            #expect(page.contains("<form method=\"get\" action=\"/packages\">"))
            #expect(page.contains("<a href=\"/packages/\(first.repository.underlying)\">\(first.name)</a>"))
            #expect(!page.contains("<script src"))
            let named = Self.text(await Self.get("/packages?name=\(first.name)", from: site))
            #expect(named.contains("value=\"\(first.name)\""))
            #expect(Self.text(await Self.get("/packages?name=no-such-library", from: site)).contains("No package matches."))
            #expect(await Self.get("/packages?class=control", from: site) == nil)
            #expect(Self.text(await Self.get("/packages?class=atom", from: site)).contains("<h2>Atoms</h2>"))
            let one = await Self.get("/packages/\(first.repository.underlying)", from: site)
            #expect(one?.status == .ok)
            #expect(Self.text(one).contains("<h1>\(first.name)</h1>"))
            #expect(Self.text(one).contains("https://github.com/\(first.repository.underlying)"))
            #expect(Self.text(await Self.get("/packages/\(first.repository.underlying).json", from: site)) == JSON(first).serialize())
            #expect(await Self.get("/packages/invented/no-such-library", from: site)?.status == .notFound)
            let status = try await pages.status()
            #expect(Int(clamping: status.packages) == catalogue.entries.count)
            #expect(Self.text(await Self.get("/packages/status.json", from: site)) == JSON(status: status).serialize())
            #expect(Self.text(await Self.get("/packages/status", from: site)).contains("<h1>Status</h1>"))

            let (hiding, hidden) = try await Self.site(hiding: [first.repository])
            let without = try await hidden.catalogue(stated: nil, name: nil)
            #expect(without.entries.map(\.repository) == catalogue.entries.map(\.repository).filter { $0 != first.repository })
            #expect(without.entries.allSatisfy { !$0.takes.contains(first.repository) && !$0.taken.contains(first.repository) })
            #expect(await Self.get("/packages/\(first.repository.underlying)", from: hiding)?.status == .notFound)
            #expect(Int(clamping: try await hidden.status().packages) == without.entries.count)
        }

        @Test func `the work list's copy is the use case's work list`() async throws {
            let (site, pages) = try await Self.site()
            let answer = await Self.get("/repositories.json", from: site)
            #expect(answer?.status == .ok)
            let worklist = try await pages.worklist(run: nil, repository: nil)
            #expect(
                Set(worklist.items)
                    == Set(Census.Run.Reading.Unsound.findings.filter { $0.rule != .privateDependency }.map(Census.Worklist.Item.init))
            )
            #expect(Self.text(answer) == JSON(worklist).serialize())
        }

        @Test func `the findings' and the runs' copies are the use case's`() async throws {
            let (site, pages) = try await Self.site()
            let rule = Census.Rule.classPlacement
            let findings = await Self.get(Census.Pages.Page.findings(nil, rule).copy, from: site)
            #expect(Self.text(findings) == JSON(findings: try await pages.findings(run: nil, rule: rule)).serialize())
            let runs = await Self.get(Census.Pages.Page.runs.copy, from: site)
            #expect(Self.text(runs) == JSON(runs: try await pages.runs()).serialize())
        }

        @Test func `a tool answers its page's copy`() async throws {
            let (_, pages) = try await Self.site()
            let call = Census.Pages.Call.worklist(.init(run: nil, repository: nil))
            #expect(try await Census.MCP.answer(call, from: pages) == JSON(try await pages.worklist(run: nil, repository: nil)))
        }

        @Test func `a page is HTML, and what is not held is not found`() async throws {
            let (site, _) = try await Self.site()
            let page = await Self.get("/repositories", from: site)
            #expect(page?.status == .ok)
            #expect(Self.text(page).hasPrefix("<!doctype html>") || Self.text(page).hasPrefix("<!DOCTYPE html>"))
            #expect(await Self.get("/repositories/nobody/nothing", from: site)?.status == .notFound)
            #expect(await Self.get("/repositories.json?run=99", from: site)?.status == .notFound)
            #expect(await Self.get("/elsewhere", from: site) == nil)
        }

        @Test func `a hidden repository's packages are on no page`() async throws {
            let first = try #require(Census.Run.Reading.Unsound.findings.first)
            let repository = Census.Repository.ID(first.package.underlying.split(separator: "/").prefix(2).joined(separator: "/"))
            let (site, pages) = try await Self.site(hiding: [repository])
            let worklist = try await pages.worklist(run: nil, repository: nil)
            #expect(!worklist.items.isEmpty || Census.Run.Reading.Unsound.findings.allSatisfy { Census.Package.lies($0.package, in: repository) })
            #expect(worklist.items.allSatisfy { !Census.Package.lies($0.package, in: repository) })
            #expect(await Self.get(Census.Pages.Page.repository(repository, nil).copy, from: site)?.status == .notFound)
        }
    }

    extension `Census.Site Tests` {
        @Suite(.timeLimit(.minutes(1))) struct Sweeps {
            static var held: Census.Repository.ID {
                let first = Census.Run.Reading.Unsound.findings.first?.package.underlying ?? ""
                return Census.Repository.ID(first.split(separator: "/").prefix(2).joined(separator: "/"))
            }

            static var other: Census.Repository.ID {
                Census.Run.Reading.unsound.revisions.map(\.revision.repository.id).first { $0 != held } ?? "none/none"
            }

            static let retired: Census.Repository.ID = "stack/retired"

            static func site(hiding hidden: Set<Census.Repository.ID> = []) async throws -> (Census.Site, Census.Pages) {
                let database = try SQLite.Database()
                let store = Census.Store(database)
                try await store.install()
                _ = try await store.ingest(.unsound)
                _ = try await store.record(
                    .invented(
                        at: 1_000,
                        checks: [(held, .invented(7), .red), (other, .invented(8), .green), (retired, .invented(9), .red)],
                        lint: [(held, .invented(7), .swiftLinter, 4), (other, .invented(8), .swiftFormat, 1), (retired, .invented(9), .swiftLinter, 2)]
                    )
                )
                _ = try await store.record(.invented(.macos, at: 1_100, checks: [(held, .invented(7), .green)]))
                let pages = try await `Census.Site Tests`.pages(database, hiding: hidden)
                return (Census.Site(pages: pages), pages)
            }

            @Test func `the checks' and the lint counts' copies are the use case's`() async throws {
                let (site, pages) = try await Self.site()
                let red = await Self.get(Census.Pages.Page.checks(nil, nil, .red).copy, from: site)
                #expect(red?.status == .ok)
                let checks = try await pages.checks(repository: nil, kind: nil, state: .red)
                #expect(checks.map(\.repository) == [Self.held])
                #expect(Self.text(red) == JSON(checks: checks).serialize())
                let lint = await Self.get(Census.Pages.Page.lint(Self.other, .swiftFormat).copy, from: site)
                #expect(Self.text(lint) == JSON(lint: try await pages.lint(repository: Self.other, tool: .swiftFormat)).serialize())
                #expect(try await pages.lint(repository: Self.other, tool: .swiftFormat).map(\.findings) == [1])
            }

            @Test func `the page of a repository shows its latest checks and lint counts`() async throws {
                let (site, pages) = try await Self.site()
                let copy = await Self.get(Census.Pages.Page.repository(Self.held, nil).copy, from: site)
                #expect(copy?.status == .ok)
                let expected = JSON(
                    try await pages.worklist(run: nil, repository: Self.held),
                    checks: try await pages.checks(repository: Self.held, kind: nil, state: nil),
                    lint: try await pages.lint(repository: Self.held, tool: nil),
                    placement: try await pages.placement(owner: nil, repository: Self.held).first
                )
                #expect(Self.text(copy) == expected.serialize())
                #expect(try await pages.checks(repository: Self.held, kind: nil, state: nil).map(\.state) == [.red, .green])
                let call = Census.Pages.Call.worklist(.init(run: nil, repository: Self.held))
                #expect(try await Census.MCP.answer(call, from: pages) == expected)
                let page = await Self.get(Census.Pages.address(worklist: Self.held), from: site)
                #expect(Self.text(page).contains("Checks"))
                #expect(Self.text(page).contains("red"))
            }

            @Test func `a tool answers the checks' and the lint counts' copies`() async throws {
                let (_, pages) = try await Self.site()
                let checks = Census.Pages.Call.checks(.init(repository: nil, kind: .linux, state: nil))
                #expect(try await Census.MCP.answer(checks, from: pages) == JSON(checks: try await pages.checks(repository: nil, kind: .linux, state: nil)))
                let lint = Census.Pages.Call.lint(.init(repository: Self.held, tool: nil))
                #expect(try await Census.MCP.answer(lint, from: pages) == JSON(lint: try await pages.lint(repository: Self.held, tool: nil)))
                let server = Census.MCP.server(pages, version: "invented")
                let names = server.tools.map(\.definition.name)
                #expect(names.contains("census_checks") && names.contains("census_lint"))
                let tool = try #require(server.tools.first { $0.definition.name == "census_checks" })
                #expect(await tool.call(.object([("kind", .string("linux"))])).isError != true)
                #expect(await tool.call(.object([("kind", .string("solaris"))])).isError == true)
            }

            @Test func `a hidden repository's checks and lint counts are on no page`() async throws {
                let (site, pages) = try await Self.site(hiding: [Self.other])
                #expect(try await pages.checks(repository: nil, kind: nil, state: nil).allSatisfy { $0.repository != Self.other })
                #expect(try await pages.lint(repository: nil, tool: nil).allSatisfy { $0.repository != Self.other })
                #expect(await Self.get(Census.Pages.Page.checks(Self.other, nil, nil).copy, from: site)?.status == .notFound)
                #expect(await Self.get(Census.Pages.address(lint: Self.other), from: site)?.status == .notFound)
            }

            @Test func `a repository the latest run does not hold has no checks or lint counts on a page`() async throws {
                let (_, pages) = try await Self.site()
                #expect(try await pages.checks(repository: nil, kind: nil, state: nil).allSatisfy { $0.repository != Self.retired })
                #expect(try await pages.checks(repository: Self.retired, kind: nil, state: nil).isEmpty)
                #expect(try await pages.lint(repository: nil, tool: nil).allSatisfy { $0.repository != Self.retired })
                let database = try SQLite.Database()
                let store = Census.Store(database)
                try await store.install()
                _ = try await store.record(.invented(at: 1_000, checks: [(Self.held, .invented(7), .red)]))
                #expect(try await `Census.Site Tests`.pages(database).checks(repository: nil, kind: nil, state: nil).isEmpty)
                #expect(try await store.checks().count == 1)
            }

            @Test func `the checks and the lint counts are pages`() async throws {
                let (site, _) = try await Self.site()
                let checks = await Self.get(Census.Pages.address(checks: nil), from: site)
                #expect(checks?.status == .ok)
                #expect(Self.text(checks).contains(Self.other.underlying))
                #expect(await Self.get(Census.Pages.address(lint: nil), from: site)?.status == .ok)
                #expect(await Self.get(Census.Pages.address(rules: nil), from: site)?.status == .ok)
                #expect(await Self.get(Census.Pages.Page.sweeps(nil, nil, nil).copy, from: site)?.status == .ok)
                #expect(await Self.get(Census.Pages.address(sweeps: nil, sweep: 999), from: site)?.status == .notFound)
                #expect(await Self.get(Census.Pages.address(results: Self.other), from: site)?.status == .ok)
                #expect(await Self.get(Census.Pages.Page.days(Self.other, nil).copy, from: site)?.status == .ok)
            }

            @Test func `the allocation counts and the readiness are pages, copies and tools`() async throws {
                let (site, pages) = try await Self.site()
                let database = try SQLite.Database()
                let store = Census.Store(database)
                try await store.install()
                _ = try await store.ingest(.unsound)
                let at = Time.Instant(secondsSinceUnixEpoch: 2_000)
                let run = "https://invented.example/runs/gates"
                _ = try await store.record(
                    Census.Sweep(
                        kind: .linuxRelease,
                        run: run,
                        at: at,
                        results: [],
                        lint: [],
                        gates: [.init(repository: Self.held, head: .invented(7), kind: .allocations, state: .red, detail: "", run: run, at: at)],
                        counts: [
                            .init(repository: Self.held, head: .invented(7), target: "T", call: "T.a()", count: 2, expected: 1, held: false, run: run, at: at),
                            .init(repository: Self.retired, head: .invented(9), target: "R", call: "R.a()", count: 0, expected: 0, held: true, run: run, at: at),
                        ],
                        uncounted: [.init(repository: Self.held, head: .invented(7), target: "T", declaration: "T.map(_:)", reason: "generic", run: run, at: at)]
                    )
                )
                let gated = try await `Census.Site Tests`.pages(database)
                let counts = try await gated.counts(repository: nil)
                #expect(counts.counts.map(\.call) == ["T.a()"])
                #expect(counts.uncounted.map(\.reason) == ["generic"])
                let gatedSite = Census.Site(pages: gated)
                let copy = await Self.get(Census.Pages.Page.counts(nil).copy, from: gatedSite)
                #expect(Self.text(copy) == JSON(allocations: counts).serialize())
                let page = await Self.get(Census.Pages.address(counts: Self.held), from: gatedSite)
                #expect(page?.status == .ok)
                #expect(Self.text(page).contains("generic"))
                let ready = try await gated.ready(repository: nil)
                #expect(!ready.isEmpty)
                #expect(ready.allSatisfy { !$0.isReady })
                #expect(Self.text(await Self.get(Census.Pages.Page.ready(nil).copy, from: gatedSite)) == JSON(ready: ready).serialize())
                #expect(await Self.get(Census.Pages.address(ready: Self.held), from: gatedSite)?.status == .ok)
                #expect(await Self.get(Census.Pages.address(ready: Self.retired), from: gatedSite)?.status == .notFound)
                #expect(try await Census.MCP.answer(.ready(.init(repository: Self.held)), from: gated) == JSON(ready: try await gated.ready(repository: Self.held)))
                let names = Census.MCP.server(pages, version: "invented").tools.map(\.definition.name)
                #expect(names.contains("census_counts") && names.contains("census_ready"))
                #expect(await Self.get(Census.Pages.address(counts: nil), from: site)?.status == .ok)
            }

            @Test func `an address asks what it names, and a word outside a vocabulary asks nothing`() {
                func asked(_ address: String) -> Census.Pages.Asked? {
                    Census.Pages.Asked(IETF.RFC.`9110`.Message.Request<[Byte]>(method: .get, target: .init(unchecked: address)))
                }
                let repository: Census.Repository.ID = "stack/buffer"
                guard case .checks(let checks) = asked(Census.Pages.Page.checks(repository, .macos, .red).copy)?.call else {
                    Issue.record("the address of the checks asks no checks")
                    return
                }
                #expect(checks.input == .init(repository: repository, kind: .macos, state: .red))
                guard case .lint(let lint) = asked(Census.Pages.address(lint: repository, tool: .swiftLinter))?.call else {
                    Issue.record("the address of the lint counts asks no lint counts")
                    return
                }
                #expect(lint.input == .init(repository: repository, tool: .swiftLinter))
                guard case .checks(let encoded) = asked("/repositories/checks?repository=stack%2Fbuffer")?.call else {
                    Issue.record("an encoded repository asks no checks")
                    return
                }
                #expect(encoded.input.repository == repository)
                #expect(asked("/repositories/checks?kind=solaris") == nil)
                #expect(asked("/repositories/checks?state=amber") == nil)
                #expect(asked("/repositories/lint.json?tool=pylint") == nil)
                guard case .rules(let rules) = asked(Census.Pages.address(rules: nil, tool: .swiftLinter, rule: "compound type name"))?.call else {
                    Issue.record("the address of a rule asks no rules")
                    return
                }
                #expect(rules.input == .init(repository: nil, tool: .swiftLinter, rule: "compound type name"))
                guard case .rules(let plus) = asked("/repositories/rules?rule=compound+type+name")?.call else {
                    Issue.record("a rule spelled with + asks no rules")
                    return
                }
                #expect(plus.input.rule == "compound type name")
                guard case .sweeps(let sweeps) = asked(Census.Pages.Page.sweeps(.linux, 3, nil).copy)?.call else {
                    Issue.record("the address of a sweep asks no sweeps")
                    return
                }
                #expect(sweeps.input == .init(kind: .linux, sweep: 3, limit: nil))
                guard case .results(let results) = asked(Census.Pages.address(results: repository, kind: .macos))?.call else {
                    Issue.record("the address of the results asks no results")
                    return
                }
                #expect(results.input == .init(repository: repository, kind: .macos, limit: nil))
                guard case .days(let days) = asked(Census.Pages.address(days: repository))?.call else {
                    Issue.record("the address of the days asks no days")
                    return
                }
                #expect(days.input == .init(repository: repository, kind: nil))
                #expect(asked("/repositories/results") == nil)
                #expect(asked("/repositories/sweeps?sweep=0") == nil)
            }

            @Test func `the running plans show only the repositories the pages show, of the last 8 hours`() async throws {
                let database = try SQLite.Database()
                let store = Census.Store(database)
                try await store.install()
                _ = try await store.ingest(.unsound)
                let now = Time.Instant(secondsSinceUnixEpoch: 100_000)
                let running = Census.Sweep.Plan(
                    kind: .linux,
                    run: "https://invented.example/runs/running",
                    started: .init(secondsSinceUnixEpoch: 100_000 - 3_600),
                    parts: [.init(id: "linux-1", repositories: [Self.held, Self.other, Self.retired])]
                )
                let stale = Census.Sweep.Plan(
                    kind: .linux,
                    run: "https://invented.example/runs/stale",
                    started: .init(secondsSinceUnixEpoch: 100_000 - 9 * 3_600),
                    parts: [.init(id: "linux-1", repositories: [Self.held])]
                )
                try await Census.Sweep.Plan.record(running, in: database)
                try await Census.Sweep.Plan.record(stale, in: database)
                let pages = try await `Census.Site Tests`.pages(database, hiding: [Self.other], now: { now })
                let plans = try await pages.plans()
                #expect(plans.map(\.run) == [running.run])
                #expect(plans.first?.parts == [.init(id: "linux-1", repositories: [Self.held])])
                await #expect(throws: Census.Absence.notFound) { try await `Census.Site Tests`.pages(database).plans() }
                #expect(try await Census.MCP.answer(.plans(.init()), from: pages) == JSON(plans: plans))
                #expect(Census.MCP.server(pages, version: "invented").tools.map(\.definition.name).contains("census_plans"))
            }

            static func get(_ address: String, from site: Census.Site) async -> Census.Site.Answer? {
                await `Census.Site Tests`.get(address, from: site)
            }

            static func text(_ answer: Census.Site.Answer?) -> String {
                `Census.Site Tests`.text(answer)
            }
        }
    }

    extension `Census.Site Tests` {
        @Suite(.timeLimit(.minutes(1))) struct Placement {
            static let open = Census.Placement(repository: .init("invented/open")!, visibility: .public, archived: false, statement: .init(class: .product))
            static let closed = Census.Placement(repository: .init("invented/closed")!, visibility: .private, archived: false, statement: .init(class: .host))
            static let kept = Census.Placement(repository: .init("someone/kept")!, visibility: .public, archived: true)
            static let secret = Census.Placement(repository: .init("someone/secret")!, visibility: .private, archived: false)
            static let inside = Census.Placement(repository: .init("someone/inside")!, visibility: .internal, archived: false)

            static var listing: Census.Placement.Listing {
                .init(owners: ["invented", "someone"], placements: [closed, open, secret, kept, inside], at: .init(secondsSinceUnixEpoch: 1_000))
            }

            static func site(showing shown: Set<GitHub.Repository.Visibility> = [.public]) async throws -> (Census.Site, Census.Pages) {
                let database = try SQLite.Database()
                let store = Census.Store(database)
                try await store.install()
                _ = try await store.ingest(.unsound)
                _ = try await store.place(try Census.Placement.Listing(parsing: Array(JSON(listing).serialize().utf8)))
                let pages = Census.Pages(database, showing: shown)
                return (Census.Site(pages: pages), pages)
            }

            @Test func `a private repository is in no public answer, and its address answers as one that was never placed`() async throws {
                let (site, pages) = try await Self.site()
                #expect(try await pages.placement(owner: nil, repository: nil) == [Self.open, Self.kept])
                let copy = `Census.Site Tests`.text(await `Census.Site Tests`.get(Census.Pages.Page.placement(nil).copy, from: site))
                #expect(copy == JSON(placement: [Self.open, Self.kept]).serialize())
                let page = `Census.Site Tests`.text(await `Census.Site Tests`.get(Census.Pages.address(placement: nil), from: site))
                let tool = try await Census.MCP.answer(.placement(.init(owner: nil, repository: nil)), from: pages).serialize()
                for answer in [copy, page, tool] {
                    #expect(answer.contains("invented/open"))
                    #expect(!answer.contains("invented/closed") && !answer.contains("someone/secret") && !answer.contains("someone/inside"))
                }
                for repository in ["invented/closed", "someone/secret", "someone/inside"] {
                    for form in [Census.Pages.Form.page, .json] {
                        let pages: [Census.Pages.Page] = [.repository(Census.Repository.ID(repository), nil), .repository("nobody/nothing", nil)]
                        let addresses = pages.map { form == .page ? $0.address : $0.copy }
                        let asked = await `Census.Site Tests`.get(addresses[0], from: site)
                        let never = await `Census.Site Tests`.get(addresses[1], from: site)
                        #expect(asked?.status == .notFound)
                        #expect(asked?.content == never?.content)
                    }
                    let call = Census.Pages.Call.placement(.init(owner: nil, repository: Census.Repository.ID(repository)))
                    await #expect(throws: Census.Absence.notFound) { try await Census.MCP.answer(call, from: pages) }
                }
                let owned = await `Census.Site Tests`.get(Census.Pages.Page.placement("someone").copy, from: site)
                #expect(`Census.Site Tests`.text(owned) == JSON(placement: [Self.kept]).serialize())
            }

            @Test func `a placed library shows its depth in the latest run, and a repository the run places no library of none`() async throws {
                let database = try SQLite.Database()
                let store = Census.Store(database)
                try await store.install()
                _ = try await store.ingest(.unsound)
                let alpha = Census.Placement(repository: .init("stack/alpha")!, visibility: .public, archived: false, statement: .init(class: .atom))
                let kappa = Census.Placement(repository: .init("stack/kappa")!, visibility: .public, archived: false, statement: .init(class: .atom))
                _ = try await store.place(.init(owners: ["stack", "invented"], placements: [alpha, kappa, Self.open], at: .init(secondsSinceUnixEpoch: 1)))
                let pages = Census.Pages(database)
                let placed = try await pages.placement(owner: nil, repository: nil)
                #expect(placed == [Self.open, alpha.at(depth: 0), kappa.at(depth: 2)])
                let copy = `Census.Site Tests`.text(await `Census.Site Tests`.get(Census.Pages.Page.placement(nil).copy, from: Census.Site(pages: pages)))
                #expect(copy.contains(#""repository":"stack/kappa","owner":"stack","visibility":"public","archived":false,"class":"atom","depth":2"#))
                let page = `Census.Site Tests`.text(await `Census.Site Tests`.get(Census.Pages.address(placement: nil), from: Census.Site(pages: pages)))
                #expect(page.contains("Depth"))
            }

            @Test func `an answerer that shows every visibility answers the private repositories`() async throws {
                let (site, pages) = try await Self.site(showing: [.public, .private, .internal])
                #expect(try await pages.placement(owner: nil, repository: nil) == [Self.closed, Self.open, Self.inside, Self.kept, Self.secret])
                let tool = try await Census.MCP.answer(.placement(.init(owner: "someone", repository: nil)), from: pages)
                #expect(tool == JSON(placement: [Self.inside, Self.kept, Self.secret]))
                let one = await `Census.Site Tests`.get(Census.Pages.Page.placement(nil).copy, from: site)
                #expect(`Census.Site Tests`.text(one).contains("invented/closed"))
            }

            @Test func `a public repository's page and copy say where it is held, also when no run holds it`() async throws {
                let (site, pages) = try await Self.site()
                let repository = Census.Repository.ID("invented/open")
                let copy = await `Census.Site Tests`.get(Census.Pages.Page.repository(repository, nil).copy, from: site)
                #expect(copy?.status == .ok)
                let expected = JSON(try await pages.worklist(run: nil, repository: repository), checks: [], lint: [], placement: Self.open)
                #expect(`Census.Site Tests`.text(copy) == expected.serialize())
                #expect(`Census.Site Tests`.text(copy).contains(#""class":"product""#))
                #expect(try await Census.MCP.answer(.worklist(.init(run: nil, repository: repository)), from: pages) == expected)
                let page = `Census.Site Tests`.text(await `Census.Site Tests`.get(Census.Pages.address(worklist: repository), from: site))
                #expect(page.contains("Placement") && page.contains("product"))
            }

            @Test func `a listing replaces what was held of the owners it names, and keeps the rest`() async throws {
                let database = try SQLite.Database()
                let store = Census.Store(database)
                try await store.install()
                _ = try await store.place(Self.listing)
                let moved = Census.Placement(repository: .init("invented/moved")!, visibility: .public, archived: false, statement: .init(class: .atom))
                #expect(try await store.place(.init(owners: ["invented"], placements: [moved], at: .init(secondsSinceUnixEpoch: 2_000))) == 1)
                #expect(try await store.placements().map(\.repository.description) == ["invented/moved", "someone/inside", "someone/kept", "someone/secret"])
                #expect(throws: Census.Inventory.Error.self) {
                    try Census.Placement.Listing(parsing: Array(JSON(Census.Placement.Listing(owners: ["invented"], placements: [Self.kept], at: .init(secondsSinceUnixEpoch: 1))).serialize().utf8))
                }
            }
        }
    }

    @Suite(.timeLimit(.minutes(1))) struct `Census.Store Tests` {
        @Test func `a run read from one repository carries the others over`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            let whole = Census.Run.Reading.unsound
            let first = try await store.ingest(whole)
            let one = try #require(whole.revisions.first)
            let reading = Census.Run.Reading(name: "one", at: whole.at, revisions: [one])
            let second = try await store.ingest(reading, carrying: nil)
            #expect(second.stored == 0)
            let before = Set(try await store.repositories(in: first.run).map(\.underlying))
            let after = Set(try await store.repositories(in: second.run).map(\.underlying))
            #expect(after == before)
            #expect(
                try await `Census.Site Tests`.pages(database).worklist(run: second.run, repository: nil)
                    == `Census.Site Tests`.pages(database).worklist(run: first.run, repository: nil)
            )
        }

        @Test func `a repository the fleet no longer holds is not carried`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            let whole = Census.Run.Reading.unsound
            let first = try await store.ingest(whole)
            let one = try #require(whole.revisions.first)
            let all = Set(try await store.repositories(in: first.run).map(\.underlying))
            let gone = try #require(all.first { $0 != one.revision.repository.id.underlying })
            let fleet = Set(all.filter { $0 != gone }.map { Census.Repository.ID($0) })
            let second = try await store.ingest(Census.Run.Reading(name: "one", at: whole.at, revisions: [one]), carrying: nil, within: fleet)
            #expect(Set(try await store.repositories(in: second.run).map(\.underlying)) == all.subtracting([gone]))
        }
    }
    extension `Census.Site Tests` {
        @Suite(.timeLimit(.minutes(1))) struct Finder {
            static let fork = Census.Placement(
                repository: .init("stack-forks/owner-tool")!,
                visibility: .public,
                archived: false,
                description: "The tool over the stack.",
                statement: .init(class: .fork, upstream: "https://github.com/owner/tool", matches: "1.2.0")
            )
            static let retired = Census.Placement(
                repository: .init("stack-forks/owner-old")!,
                visibility: .public,
                archived: true,
                statement: .init(class: .fork, upstream: "https://github.com/owner/old")
            )
            static let vendor = Census.Placement(
                repository: .init("stack/vendor")!,
                visibility: .public,
                archived: false,
                description: "A vendor's API.",
                statement: .init(class: .composition, organization: "stack-interfaces")
            )
            static let app = Census.Placement(
                repository: .init("stack/app")!,
                visibility: .public,
                archived: false,
                statement: .init(class: .product, organization: "stack-interfaces")
            )

            static func site() async throws -> (Census.Site, Census.Pages) {
                let database = try SQLite.Database()
                let store = Census.Store(database)
                try await store.install()
                _ = try await store.ingest(.unsound)
                let listing = Census.Placement.Listing(owners: ["stack", "stack-forks"], placements: [fork, retired, vendor, app], at: .init(secondsSinceUnixEpoch: 1))
                _ = try await store.place(listing)
                let pages = try await `Census.Site Tests`.pages(database)
                return (Census.Site(pages: pages), pages)
            }

            @Test func `an organization filter lists exactly the packages placed in it, and an organization not held is not found`() async throws {
                let (site, _) = try await Self.site()
                let forks = `Census.Site Tests`.text(await `Census.Site Tests`.get("/packages.json?organization=stack-forks", from: site))
                #expect(forks == JSON(placement: [Self.fork]).serialize())
                let interfaces = `Census.Site Tests`.text(await `Census.Site Tests`.get("/packages.json?organization=stack-interfaces", from: site))
                #expect(interfaces == JSON(placement: [Self.vendor]).serialize())
                let page = `Census.Site Tests`.text(await `Census.Site Tests`.get("/packages?organization=stack-forks", from: site))
                #expect(page.contains("<a href=\"https://github.com/stack-forks/owner-tool\">owner-tool</a>"))
                #expect(page.contains("https://github.com/owner/tool 1.2.0"))
                #expect(!page.contains("owner-old"))
                #expect(`Census.Site Tests`.text(await `Census.Site Tests`.get("/packages?organization=stack-forks&name=nothing", from: site)).contains("No package matches."))
                #expect(await `Census.Site Tests`.get("/packages?organization=nobody", from: site)?.status == .notFound)
                let all = `Census.Site Tests`.text(await `Census.Site Tests`.get("/packages", from: site))
                #expect(all.contains("href=\"/packages?organization=stack-forks\""))
                #expect(all.contains("href=\"/packages?organization=stack-interfaces\""))
            }

            @Test func `the finder's first screen is the search, the filters and the packages, and the rest is on the status page`() async throws {
                let (site, pages) = try await Self.site()
                let page = `Census.Site Tests`.text(await `Census.Site Tests`.get("/packages", from: site))
                let form = try #require(page.firstRange(of: "<form"))
                let table = try #require(page.firstRange(of: "<table"))
                #expect(form.lowerBound < table.lowerBound)
                #expect(!page.contains(">Depth</th>"))
                #expect(!page.contains("Swift packages. Each"))
                #expect(page.contains("href=\"/packages/status\""))
                #expect(!page.contains("<nav class=\"site-chips\">"))
                let filtered = `Census.Site Tests`.text(await `Census.Site Tests`.get("/packages?platform=linux", from: site))
                #expect(filtered.contains("<h1>Packages</h1>"))
                #expect(!filtered.contains("<nav class=\"site-chips\">"))
                let status = `Census.Site Tests`.text(await `Census.Site Tests`.get("/packages/status", from: site))
                #expect(status.contains("<h2>Classes</h2>"))
                #expect(status.contains("<nav class=\"site-chips\">"))
                let work = [
                    Census.Pages.address(worklist: nil), Census.Pages.address(findings: nil), Census.Pages.address(thinning: nil),
                    Census.Pages.address(roles: nil), Census.Pages.address(namesakes: nil), Census.Pages.address(shapes: nil),
                    Census.Pages.address(locks: nil), Census.Pages.Page.runs.address, Census.Pages.address(checks: nil),
                    Census.Pages.address(lint: nil),
                ]
                for section in work {
                    #expect(status.contains("href=\"\(section)\""))
                }
                #expect(status.contains(">Depth</th>"))
                let entry = try #require(try await pages.catalogue(stated: nil, name: nil).entries.first { !$0.products.isEmpty })
                let one = `Census.Site Tests`.text(await `Census.Site Tests`.get("/packages/\(entry.repository.underlying)", from: site))
                #expect(one.contains(".package(url:"))
                #expect(!one.contains("<nav class=\"site-chips\">"))
                for product in entry.products {
                    #expect(one.contains(".product(name: &quot;\(product)&quot;, package: &quot;\(entry.name)&quot;)") || one.contains(".product(name: \"\(product)\", package: \"\(entry.name)\")"))
                }
            }
        }
    }
#endif
