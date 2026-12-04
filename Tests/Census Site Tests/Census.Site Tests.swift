#if Site && MCP && ISO_9075
    import Byte
    import Census
    import Census_API
    import Census_Inventory
    import Census_MCP
    import Census_Pages
    import Census_Site
    import Census_Store
    import Census_Test_Support
    import JSON
    import RFC_9110
    import SQLite
    import Tagged
    import Testing

    /// Every page is the use case's answer, written as its JSON copy or drawn as HTML; a hidden repository's packages
    /// are on no page.
    @Suite(.timeLimit(.minutes(1))) struct `Census.Site Tests` {
        static func site(hiding hidden: Set<Census.Repository.ID> = []) async throws -> (Census.Site, Census.Pages) {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            _ = try await store.ingest(.unsound)
            let pages = Census.Pages(database, hiding: hidden)
            return (Census.Site(pages: pages), pages)
        }

        static func get(_ address: String, from site: Census.Site) async -> Census.Site.Answer? {
            await site.answer(IETF.RFC.`9110`.Message.Request<[Byte]>(method: .get, target: .init(unchecked: address)))
        }

        static func text(_ answer: Census.Site.Answer?) -> String {
            String(decoding: (answer?.content ?? []).map(\.bitPattern), as: UTF8.self)
        }

        @Test func `the work list's copy is the use case's work list`() async throws {
            let (site, pages) = try await Self.site()
            let answer = await Self.get("/repositories.json", from: site)
            #expect(answer?.status == .ok)
            let worklist = try await pages.worklist(run: nil, repository: nil)
            #expect(worklist == Census.Worklist(Census.Run.Reading.Unsound.findings))
            #expect(Self.text(answer) == JSON(worklist).serialize())
        }

        @Test func `the findings' and the runs' copies are the use case's`() async throws {
            let (site, pages) = try await Self.site()
            let rule = Census.Rule.layerDirection
            let findings = await Self.get(Census.Pages.address(findings: rule, form: .json), from: site)
            #expect(Self.text(findings) == JSON(findings: try await pages.findings(run: nil, rule: rule)).serialize())
            let runs = await Self.get(Census.Pages.address(runs: .json), from: site)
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
            #expect(await Self.get(Census.Pages.address(worklist: repository, form: .json), from: site)?.status == .notFound)
        }
    }

    /// A run made from one repository's reading holds every other repository of the run it carries.
    @Suite(.timeLimit(.minutes(1))) struct `Census.Store carrying Tests` {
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
                try await Census.Pages(database, hiding: []).worklist(run: second.run, repository: nil)
                    == Census.Pages(database, hiding: []).worklist(run: first.run, repository: nil)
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
#endif
