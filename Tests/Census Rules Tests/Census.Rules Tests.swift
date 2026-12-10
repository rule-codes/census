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

        @Test func `a namesake is a nested type named for an atom its package does not take`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()
            let pair = GitHub.Repository.Slug(owner: "rule-codes", name: "pair")
            let error = GitHub.Repository.Slug(owner: "rule-codes", name: "error")
            let eigen = GitHub.Repository.Slug(owner: "rule-codes", name: "eigen")
            let chart = GitHub.Repository.Slug(owner: "rule-codes", name: "chart")
            let spec = GitHub.Repository.Slug(owner: "rule-codes", name: "iso-1")
            let books = GitHub.Repository.Slug(owner: "acme", name: "books")
            func library(
                _ slug: GitHub.Repository.Slug,
                _ stated: Census.Repository.Class,
                _ target: Package::Package.Target.Name,
                takes: [GitHub.Repository.Slug] = [],
                types: [Census.Declaration.Path]
            ) -> Census.Revision.Facts {
                .invented(organization: slug.owner, name: slug.name, class: stated, dependencies: takes, products: [.init(target.underlying)], targets: [target], types: types)
            }
            var taking = library(chart, .composition, "Chart", takes: [pair], types: ["Chart", "Chart.Pair"])
            taking.requirements.append(.init(package: "rule-codes/chart", target: "Chart", kind: .product, name: "Pair", provider: "pair"))
            let reading = Census.Run.Reading(
                name: "namesakes",
                at: .init(secondsSinceUnixEpoch: 100),
                revisions: [
                    library(pair, .atom, "Pair", types: ["Pair"]),
                    library(error, .atom, "Error", types: ["Error"]),
                    library(eigen, .atom, "Eigen", types: ["Eigen", "Eigen.Pair", "Eigen.Error"]),
                    taking,
                    library(spec, .standard, "ISO 1", types: ["ISO.1", "ISO.1.Pair"]),
                    library(books, .product, "Books", types: ["Books", "Books.Shelf.Pair"]),
                ]
            )
            _ = try await store.place(
                .init(
                    owners: ["rule-codes", "acme"],
                    placements: [
                        .init(repository: pair, visibility: .public, archived: false, statement: .init(class: .atom)),
                        .init(repository: error, visibility: .public, archived: false, statement: .init(class: .atom)),
                        .init(repository: eigen, visibility: .public, archived: false, statement: .init(class: .atom)),
                        .init(repository: chart, visibility: .public, archived: false, statement: .init(class: .composition)),
                        .init(repository: spec, visibility: .public, archived: false, statement: .init(class: .standard)),
                        .init(repository: books, visibility: .private, archived: false, statement: .init(class: .product)),
                    ],
                    at: reading.at
                )
            )
            let ingestion = try await store.ingest(reading)
            let namesakes = try await Census.Rules(database).namesakes(in: ingestion.run)
            #expect(
                namesakes == [
                    .init(atom: "rule-codes/pair", repository: "acme/books", path: "Books.Shelf.Pair", kind: .struct),
                    .init(atom: "rule-codes/pair", repository: "rule-codes/eigen", path: "Eigen.Pair", kind: .struct),
                ]
            )
            #expect(Census.Namesake.filtered(namesakes, hiding: { $0 == "acme/books" }).map(\.repository) == ["rule-codes/eigen"])
            #expect(Census.Namesake.filtered(namesakes, hiding: { _ in false }, atom: "rule-codes/error") == [])
        }

        @Test func `upstream fork, product boundary, duplicate downstream and thinning enforce top-layer architecture`() async throws {
            let database = try SQLite.Database()
            let store = Census.Store(database)
            try await store.install()

            let alphaSlug = GitHub.Repository.Slug(owner: "rule-codes", name: "alpha")
            let betaSlug = GitHub.Repository.Slug(owner: "rule-codes", name: "beta")
            let outsideSlug = GitHub.Repository.Slug(owner: "outside", name: "swift-tagged")
            let forkSlug = GitHub.Repository.Slug(owner: "rule-consortium", name: "swift-tagged")
            let booksSlug = GitHub.Repository.Slug(owner: "acme", name: "books")
            let catalogSlug = GitHub.Repository.Slug(owner: "acme", name: "catalog")
            let nlBooksSlug = GitHub.Repository.Slug(owner: "acme", name: "nl.books")
            let hostSlug = GitHub.Repository.Slug(owner: "acme", name: "acme-host")

            let alpha = Census.Revision.Facts.invented(
                organization: "rule-codes",
                name: "alpha",
                class: .atom,
                products: ["Alpha"],
                targets: ["Alpha"],
                types: ["Alpha.Token"]
            )
            var beta = Census.Revision.Facts.invented(
                organization: "rule-codes",
                name: "beta",
                class: .composition,
                dependencies: [booksSlug],
                products: ["Beta"],
                targets: ["Beta"],
                types: ["Beta"]
            )
            beta.requirements.append(.init(package: "rule-codes/beta", target: "Beta", kind: .product, name: "Books", provider: "books"))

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
                dependencies: [booksSlug, catalogSlug],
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

            let reading = Census.Run.Reading(
                name: "architecture",
                at: .init(secondsSinceUnixEpoch: 100),
                revisions: [alpha, beta, books, catalog, nlBooks, host]
            )
            _ = try await store.place(
                .init(
                    owners: ["rule-codes", "rule-consortium", "acme"],
                    placements: [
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
                    .init(rule: .upstreamFork, package: "acme/books", detail: "outside/swift-tagged -> rule-consortium/swift-tagged")
                ]
            )

            let boundaryFindings = try await rules.findings(of: [.productBoundary], in: ingestion.run)
            #expect(
                boundaryFindings == [
                    .init(rule: .productBoundary, package: "acme/books", detail: "acme/catalog: Catalog Store (internal product target)"),
                    .init(rule: .productBoundary, package: "acme/books", detail: "acme/nl.books (product depends on instance)"),
                    .init(rule: .productBoundary, package: "rule-codes/beta", detail: "acme/books (library depends on product)"),
                ]
            )

            let duplicateFindings = try await rules.findings(of: [.duplicateDownstream], in: ingestion.run)
            #expect(
                duplicateFindings == [
                    .init(rule: .duplicateDownstream, package: "acme/books", detail: "Alpha.Token (declared in rule-codes/alpha)"),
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
