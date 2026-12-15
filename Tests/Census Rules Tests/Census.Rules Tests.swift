#if Store && Rules
    import Cardinal
    import Census
    import Census_Rules
    import Census_Store
    import Census_Test_Support
    import GitHub
    import Package
    import Path
    import SQLite
    import Tagged
    import Testing
    import Time
    import Version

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
                try Census.Query.Derived(ingestion.run).run(connection)
            }
            #expect(derived)
            let rules = Census.Rules(database)
            let derivedCatalogue = try await rules.catalogue(in: ingestion.run)
            let derivedWork = try await rules.work(in: ingestion.run)
            let firstEntry = try #require(derivedCatalogue.entries.first)
            #expect(try await rules.entry(of: firstEntry.repository, in: ingestion.run) == firstEntry)
            try await database.write { connection in
                try Census.Query.Clearing().run(connection)
            }
            let liveCatalogue = try await rules.catalogue(in: ingestion.run)
            let liveWork = try await rules.work(in: ingestion.run)
            #expect(derivedCatalogue == liveCatalogue)
            #expect(derivedWork.findings == liveWork.findings)
            #expect(derivedWork.depths == liveWork.depths)
        }

        @Test func `types of different repositories with one shape are grouped`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            #expect(try await Census.Laws.shapes(on: database) == [])
            #expect(Census.Shape.written("Swift.Array<  Element >", generics: ["Element"]) == "Array<$0>")
        }

        @Test func `a namesake is a nested type named for an atom its package does not take`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            #expect(try await Census.Laws.namesakes(on: database) == [])
            let namesakes: [Census.Namesake] = [
                .init(atom: "stack/pair", repository: "acme/books", path: "Books.Shelf.Pair", kind: .struct),
                .init(atom: "stack/pair", repository: "stack/eigen", path: "Eigen.Pair", kind: .struct),
            ]
            #expect(Census.Namesake.filtered(namesakes, hiding: { $0 == "acme/books" }).map(\.repository) == ["stack/eigen"])
            #expect(Census.Namesake.filtered(namesakes, hiding: { _ in false }, atom: "stack/error") == [])
        }

        @Test func `every stored lock is listed with where it stands, and none is judged`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            #expect(try await Census.Laws.locks(on: database) == [])
        }

        @Test func `a verdict is kept per namesake and per shape, and a later one replaces it`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            let at = Time.Instant(secondsSinceUnixEpoch: 1_795_000_000)
            let first = Census.Verdict(namesake: "stack/eigen", path: "Eigen.Pair", judgement: .duplicate, job: 212, reason: "the atom's shape")
            let shape = Census.Verdict(shape: .struct, text: "$0, $1", judgement: .different, reason: "named parts")
            _ = try await store.judge([first, shape], at: at)
            let later = Census.Verdict(namesake: "Stack/eigen", path: "Eigen.Pair", judgement: .different, reason: "a value and its vector")
            _ = try await store.judge([later], at: at)
            let held = try await Census.Rules(database).verdicts()
            #expect(Swift.Set(held) == [later, shape])
            let namesakes: [Census.Namesake] = [
                .init(atom: "stack/pair", repository: "stack/eigen", path: "Eigen.Pair", kind: .struct),
                .init(atom: "stack/pair", repository: "acme/books", path: "Books.Shelf.Pair", kind: .struct),
            ]
            #expect(Census.Namesake.judged(namesakes, by: held).map(\.verdict) == [later, nil])
            let shapes = [Census.Shape(kind: .struct, text: "$0, $1", types: []), Census.Shape(kind: .enum, text: "$0, $1", types: [])]
            #expect(Census.Shape.judged(shapes, by: held).map(\.verdict) == [shape, nil])
            #expect(Census.Verdict.refusal(of: .init(shape: .enum, text: "a, b", judgement: .duplicate, reason: "one type")) != nil)
            #expect(Census.Verdict.refusal(of: first) == nil)
        }

        @Test func `a role is a library by name, with the others that declare its top-level name`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            #expect(try await Census.Laws.roles(on: database) == [])
            #expect(try await Census.Laws.interface(on: database) == [])
            #expect(try await Census.Laws.reports(on: database) == [])
            let roles: [Census.Role] = [
                .init(holder: "stack/html", class: .composition, description: "Use this package when you build HTML pages in Swift."),
                .init(
                    holder: "stack/lock",
                    class: .atom,
                    description: "A value shared between threads.",
                    others: [.init(repository: "acme/books", path: "Lock", kind: .struct)]
                ),
                .init(holder: "stack/lock-free", class: .atom),
                .init(holder: "stack/contract", class: .atom),
                .init(holder: "stack/interface", class: .atom, description: "Calls as data.", stated: "contracts"),
            ]
            #expect(Census.Role.filtered(roles, hiding: { _ in false }, role: "contract").map(\.name) == ["interface", "contract"])
            #expect(Census.Role.filtered(roles, hiding: { _ in false }, role: "pages").map(\.name) == ["html"])
            #expect(Census.Role.filtered(roles, hiding: { _ in false }, role: "Locks").map(\.name) == ["lock", "lock-free"])
            #expect(Census.Role.filtered(roles, hiding: { _ in false }, role: "threads shared").map(\.name) == ["lock"])
            #expect(Census.Role.filtered(roles, hiding: { $0 == "acme/books" }).flatMap(\.others) == [])
            #expect(Census.Role.filtered(roles, hiding: { $0 == "stack/lock" }).map(\.name) == ["html", "lock-free", "contract", "interface"])
        }

        @Test func `a frozen type whose layout changes breaks the rule until it is restored or unfrozen`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            let rules = Census.Rules(database)
            func findings(_ commit: Swift.Int, frozen: Swift.Bool, stored: [Swift.String]) async throws -> [Census.Finding] {
                let reading = Census.Run.Reading(
                    name: "point \(commit)",
                    at: .init(secondsSinceUnixEpoch: Swift.Int64(commit)),
                    revisions: [Self.point(commit, frozen: frozen, stored: stored)]
                )
                return try await rules.findings(of: [.frozenLayoutChange], in: try await store.ingest(reading).run)
            }
            let changed = Census.Finding(rule: .frozenLayoutChange, package: "stack/point", detail: "Point: frozen as (x: Double), now (x: Double, y: Double)")
            #expect(try await findings(1, frozen: true, stored: ["x"]) == [])
            #expect(try await findings(2, frozen: true, stored: ["x", "y"]) == [changed])
            #expect(try await findings(3, frozen: true, stored: ["x", "y"]) == [changed])
            #expect(try await findings(4, frozen: true, stored: ["x"]) == [])
            #expect(try await findings(5, frozen: false, stored: ["x", "y"]) == [])
            #expect(try await findings(6, frozen: true, stored: ["x", "y"]) == [])
            #expect(try await findings(7, frozen: false, stored: ["x"]) == [])
        }

        @Test func `a type that kept its layout over enough heads and is not frozen is settled`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            let rules = Census.Rules(database)
            func settled(_ commit: Swift.Int, frozen: Swift.Bool = false, stays: Swift.Bool = false) async throws -> [Census.Settled] {
                let reading = Census.Run.Reading(
                    name: "point \(commit)",
                    at: .init(secondsSinceUnixEpoch: Swift.Int64(commit)),
                    revisions: [Self.point(commit, frozen: frozen, staysUnfrozen: stays, stored: ["x", "y"])]
                )
                return try await rules.settled(in: try await store.ingest(reading).run)
            }
            for commit in 1..<Census.Settled.heads { #expect(try await settled(commit) == []) }
            let point = Census.Settled(repository: "stack/point", path: "Point", kind: .struct, layout: "x: Double, y: Double", heads: Cardinal(UInt(Census.Settled.heads)))
            #expect(try await settled(Census.Settled.heads) == [point])
            #expect(try await settled(Census.Settled.heads + 1, stays: true) == [])
            #expect(try await settled(Census.Settled.heads + 2, frozen: true) == [])
        }

        static func point(_ commit: Swift.Int, frozen: Swift.Bool, staysUnfrozen: Swift.Bool = false, stored: [Swift.String]) -> Census.Revision.Facts {
            var facts = Census.Revision.Facts.invented(
                organization: "stack",
                name: "point",
                commit: .invented(Swift.UInt(commit)),
                class: .atom,
                products: ["Point"],
                targets: ["Point"],
                types: []
            )
            let package = facts.packages[0].id
            facts.declarations = [
                .init(
                    package: package,
                    target: "Point",
                    path: "Point",
                    stored: Cardinal(Swift.UInt(stored.count)),
                    isFrozen: frozen,
                    staysUnfrozen: staysUnfrozen,
                    file: "Sources/Point/Point.swift"
                )
            ]
            facts.members = stored.map {
                .init(package: package, target: "Point", owner: "Point", kind: .var, name: $0, result: "Double", isStored: true, file: "Sources/Point/Point.swift")
            }
            return facts
        }

        @Test func `a fork whose upstream has a newer version than it matches is a stale fork`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            let slug = GitHub.Repository.Slug(owner: "stack-forks", name: "swift-tagged")
            let upstream = "https://github.com/outside/swift-tagged"
            let fork = Census.Revision.Facts.invented(
                organization: "stack-forks",
                name: "swift-tagged",
                class: .fork,
                products: ["Tagged"],
                targets: ["Tagged"],
                types: ["Tagged"]
            )
            let reading = Census.Run.Reading(name: "forks", at: .init(secondsSinceUnixEpoch: 100), revisions: [fork])
            func stated(latest: Swift.String?) -> Census.Repository.Statement {
                .init(class: .fork, upstream: upstream, matches: "1.0.0", latest: latest)
            }
            _ = try await store.place(
                .init(
                    owners: ["stack-forks"],
                    placements: [.init(repository: slug, visibility: .public, archived: false, statement: stated(latest: "1.1.0"))],
                    at: reading.at
                )
            )
            let ingestion = try await store.ingest(reading)
            let rules = Census.Rules(database)
            #expect(
                try await rules.findings(of: [.staleFork], in: ingestion.run) == [
                    .init(rule: .staleFork, package: "stack-forks/swift-tagged", detail: "https://github.com/outside/swift-tagged: matches 1.0.0, latest 1.1.0")
                ]
            )
            #expect(try await store.placements().map(\.statement.latest) == ["1.1.0"])
            _ = try await store.state([(slug, stated(latest: "1.0.0"))], at: reading.at)
            _ = try await store.derive()
            #expect(try await rules.findings(of: [.staleFork], in: ingestion.run) == [])
            _ = try await store.state([(slug, stated(latest: nil))], at: reading.at)
            _ = try await store.derive()
            #expect(try await rules.findings(of: [.staleFork], in: ingestion.run) == [])
        }

        @Test func `a fork that holds tags on its upstream's history gives an upstream tag finding`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            let slug = GitHub.Repository.Slug(owner: "stack-forks", name: "swift-tagged")
            let upstream = "https://github.com/outside/swift-tagged"
            let fork = Census.Revision.Facts.invented(
                organization: "stack-forks",
                name: "swift-tagged",
                class: .fork,
                products: ["Tagged"],
                targets: ["Tagged"],
                types: ["Tagged"]
            )
            let reading = Census.Run.Reading(name: "forks", at: .init(secondsSinceUnixEpoch: 100), revisions: [fork])
            func stated(_ tagged: [Swift.String]?) -> Census.Repository.Statement {
                .init(class: .fork, upstream: upstream, tagged: tagged)
            }
            _ = try await store.place(
                .init(
                    owners: ["stack-forks"],
                    placements: [.init(repository: slug, visibility: .public, archived: false, statement: stated(["1.17.2 abc"]))],
                    at: reading.at
                )
            )
            let ingestion = try await store.ingest(reading)
            let rules = Census.Rules(database)
            #expect(
                try await rules.findings(of: [.upstreamTag], in: ingestion.run) == [
                    .init(rule: .upstreamTag, package: "stack-forks/swift-tagged", detail: #"tags on the history of https://github.com/outside/swift-tagged: ["1.17.2 abc"]"#)
                ]
            )
            #expect(try await store.placements().map(\.statement.tagged) == [["1.17.2 abc"]])
            _ = try await store.state([(slug, stated([]))], at: reading.at)
            _ = try await store.derive()
            #expect(try await rules.findings(of: [.upstreamTag], in: ingestion.run) == [])
            _ = try await store.state([(slug, stated(nil))], at: reading.at)
            _ = try await store.derive()
            #expect(try await rules.findings(of: [.upstreamTag], in: ingestion.run) == [])
        }

        @Test func `upstream fork, product boundary, duplicate downstream and thinning enforce top-layer architecture`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()

            let alphaSlug = GitHub.Repository.Slug(owner: "stack", name: "alpha")
            let betaSlug = GitHub.Repository.Slug(owner: "stack", name: "beta")
            let outsideSlug = GitHub.Repository.Slug(owner: "outside", name: "swift-tagged")
            let forkSlug = GitHub.Repository.Slug(owner: "stack-forks", name: "swift-tagged")
            let booksSlug = GitHub.Repository.Slug(owner: "acme", name: "books")
            let catalogSlug = GitHub.Repository.Slug(owner: "acme", name: "catalog")
            let nlBooksSlug = GitHub.Repository.Slug(owner: "acme", name: "nl.books")
            let hostSlug = GitHub.Repository.Slug(owner: "acme", name: "acme-host")

            let alpha = Census.Revision.Facts.invented(
                organization: "stack",
                name: "alpha",
                class: .atom,
                products: ["Alpha"],
                targets: ["Alpha"],
                types: ["Alpha.Token"]
            )
            var beta = Census.Revision.Facts.invented(
                organization: "stack",
                name: "beta",
                class: .composition,
                dependencies: [booksSlug],
                products: ["Beta"],
                targets: ["Beta"],
                types: ["Beta"]
            )
            beta.requirements.append(.init(package: "stack/beta", target: "Beta", kind: .product, name: "Books", provider: "books"))

            var books = Census.Revision.Facts.invented(
                organization: "acme",
                name: "books",
                class: .product,
                dependencies: [alphaSlug, outsideSlug, nlBooksSlug, catalogSlug],
                products: ["Books", "Books Store"],
                targets: ["Books", "Books Store"],
                types: ["Books.Entry", "Alpha.Token", "HTML.Card"]
            )
            books.targets = [
                .init(package: "acme/books", name: "Books", path: "Sources/Books", files: 2, lines: 120),
                .init(package: "acme/books", name: "Books Store", path: "Sources/Books Store", files: 2, lines: 80),
            ]
            books.requirements += [
                .init(package: "acme/books", target: "Books", kind: .product, name: "NL Books", provider: "nl.books"),
                .init(package: "acme/books", target: "Books", kind: .product, name: "Catalog Store", provider: "catalog"),
                .init(package: "acme/books", target: "Books", kind: .product, name: "Alpha", provider: "alpha"),
            ]
            books.imports += [
                .init(package: "acme/books", target: "Books", module: "Alpha", files: 3),
                .init(package: "acme/books", target: "Books", module: "Foundation", files: 4),
            ]
            let booksApp: Census.Package.ID = "acme/books/books-app"
            books.packages.append(.init(id: booksApp, name: "books-app", isNested: true, tools: .init(major: 6, minor: 4, patch: 0)))
            books.targets.append(.init(package: booksApp, name: "Books SwiftUI", path: "books-app/Sources/Books SwiftUI", files: 5, lines: 300))

            var catalog = Census.Revision.Facts.invented(
                organization: "acme",
                name: "catalog",
                class: .product,
                dependencies: [alphaSlug, booksSlug],
                products: ["Catalog", "Catalog Store"],
                targets: ["Catalog", "Catalog Store"],
                types: ["Catalog.Item", "HTML.Card"]
            )
            catalog.targets = [
                .init(package: "acme/catalog", name: "Catalog", path: "Sources/Catalog", files: 3, lines: 200),
                .init(package: "acme/catalog", name: "Catalog Store", path: "Sources/Catalog Store", files: 2, lines: 100),
            ]
            catalog.requirements += [
                .init(package: "acme/catalog", target: "Catalog", kind: .product, name: "Books", provider: "books"),
                .init(package: "acme/catalog", target: "Catalog", kind: .product, name: "Alpha", provider: "alpha"),
            ]
            catalog.imports += [
                .init(package: "acme/catalog", target: "Catalog", module: "Alpha", files: 2),
                .init(package: "acme/catalog", target: "Catalog", module: "Foundation", files: 2),
            ]

            var nlBooks = Census.Revision.Facts.invented(
                organization: "acme",
                name: "nl.books",
                class: .instance,
                dependencies: [booksSlug],
                products: ["NL Books"],
                targets: ["NL Books"],
                types: ["NL.Books.Profile"]
            )
            nlBooks.targets = [
                .init(package: "acme/nl.books", name: "NL Books", path: "Sources/NL Books", files: 1, lines: 50)
            ]

            var host = Census.Revision.Facts.invented(
                organization: "acme",
                name: "acme-host",
                class: .host,
                dependencies: [booksSlug, catalogSlug, forkSlug],
                products: ["Acme Host"],
                targets: ["Acme Host"],
                types: ["Acme.Host"]
            )
            host.targets = [
                .init(package: "acme/acme-host", name: "Acme Host", path: "Sources/Acme Host", files: 4, lines: 450)
            ]
            host.requirements += [
                .init(package: "acme/acme-host", target: "Acme Host", kind: .product, name: "Books Store", provider: "books"),
                .init(package: "acme/acme-host", target: "Acme Host", kind: .product, name: "Catalog Store", provider: "catalog"),
            ]

            let gammaSlug = GitHub.Repository.Slug(owner: "carol", name: "gamma")
            let statute = Census.Revision.Facts.invented(
                organization: "acme",
                name: "statute",
                class: .statute,
                dependencies: [alphaSlug, booksSlug, gammaSlug],
                products: ["Statute"],
                targets: ["Statute"],
                types: ["Statute.Text"]
            )

            let reading = Census.Run.Reading(
                name: "architecture",
                at: .init(secondsSinceUnixEpoch: 100),
                revisions: [alpha, beta, books, catalog, nlBooks, host, statute]
            )
            _ = try await store.place(
                .init(
                    owners: ["stack", "stack-forks", "acme", "carol"],
                    placements: [
                        .init(repository: gammaSlug, visibility: .public, archived: false, statement: .init(class: .composition, organization: "stack")),
                        .init(repository: alphaSlug, visibility: .public, archived: false, statement: .init(class: .atom)),
                        .init(repository: betaSlug, visibility: .public, archived: false, statement: .init(class: .composition)),
                        .init(
                            repository: forkSlug,
                            visibility: .public,
                            archived: false,
                            statement: .init(class: .fork, upstream: "https://github.com/outside/swift-tagged")
                        ),
                        .init(repository: booksSlug, visibility: .private, archived: false, statement: .init(class: .product)),
                        .init(repository: catalogSlug, visibility: .private, archived: false, statement: .init(class: .product)),
                        .init(repository: nlBooksSlug, visibility: .private, archived: false, statement: .init(class: .instance)),
                        .init(repository: hostSlug, visibility: .private, archived: false, statement: .init(class: .host)),
                    ],
                    at: reading.at
                )
            )
            let ingestion = try await store.ingest(reading)
            let rules = Census.Rules(database)

            let forkFindings = try await rules.findings(of: [.upstreamFork], in: ingestion.run)
            #expect(
                forkFindings == [
                    .init(rule: .upstreamFork, package: "acme/acme-host", detail: "stack-forks/swift-tagged (the fork itself)"),
                    .init(rule: .upstreamFork, package: "acme/books", detail: "outside/swift-tagged -> stack-forks/swift-tagged"),
                ]
            )

            let boundaryFindings = try await rules.findings(of: [.productBoundary], in: ingestion.run)
            #expect(
                boundaryFindings == [
                    .init(rule: .productBoundary, package: "acme/books", detail: "acme/catalog: Catalog Store (internal product target)"),
                    .init(rule: .productBoundary, package: "acme/books", detail: "acme/nl.books (product depends on instance)"),
                    .init(rule: .productBoundary, package: "acme/statute", detail: "acme/books (statute depends on product)"),
                    .init(rule: .productBoundary, package: "acme/statute", detail: "carol/gamma (statute depends on a library held outside its organization)"),
                    .init(rule: .productBoundary, package: "stack/beta", detail: "acme/books (library depends on product)"),
                ]
            )

            let duplicateFindings = try await rules.findings(of: [.duplicateDownstream], in: ingestion.run)
            #expect(
                duplicateFindings == [
                    .init(rule: .duplicateDownstream, package: "acme/books", detail: "Alpha.Token (declared in stack/alpha)"),
                    .init(rule: .duplicateDownstream, package: "acme/books", detail: "HTML.Card"),
                    .init(rule: .duplicateDownstream, package: "acme/catalog", detail: "HTML.Card"),
                ]
            )

            let thinning = try await rules.thinning(in: ingestion.run)
            #expect(thinning.repositories.map(\.repository.underlying) == ["acme/acme-host", "acme/books"])
            #expect(thinning.repositories[0].signal == "heavy host")
            #expect(thinning.repositories[1].signal == "leaf-heavy (60% in leaves)")
            #expect(thinning.imports.map(\.module) == ["Foundation", "Alpha"])
            #expect(thinning.imports[0].kind == .framework)
            #expect(thinning.imports[0].depth == nil)
            #expect(thinning.imports[1].kind == .library)
            #expect(thinning.imports[1].depth == 0)
            #expect(thinning.imports[1].repositories.map(\.underlying) == ["acme/books", "acme/catalog"])
        }
    }
#endif
