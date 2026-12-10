#if Store && Rules
    public import Census
    import Census_Rules
    import Census_Store
    import GitHub
    import Package
    public import ISO_9075_Call_Level_Interface
    import Tagged
    import Time

    extension Census.Laws {
        public static func namesakes<Database: ISO.`9075`.Database>(
            on database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            var taking = library(.composition, "chart", dependencies: [slug("pair")], products: ["Chart"], targets: ["Chart"], types: ["Chart", "Chart.Pair"])
            taking.requirements.append(.init(package: package("chart"), target: "Chart", kind: .product, name: "Pair", provider: "pair"))
            let books = GitHub.Repository.Slug(owner: "acme", name: "books")
            let reading = Census.Run.Reading(
                name: "namesakes",
                at: .init(secondsSinceUnixEpoch: 1_795_000_000),
                revisions: [
                    library(.atom, "pair", products: ["Pair"], targets: ["Pair"], types: ["Pair"]),
                    library(.atom, "error", products: ["Error"], targets: ["Error"], types: ["Error"]),
                    library(.atom, "eigen", products: ["Eigen"], targets: ["Eigen"], types: ["Eigen", "Eigen.Pair", "Eigen.Error"]),
                    taking,
                    library(.standard, "iso-1", products: ["ISO 1"], targets: ["ISO 1"], types: ["ISO.1", "ISO.1.Pair"]),
                    .invented(organization: books.owner, name: books.name, class: .product, products: ["Books"], targets: ["Books"], types: ["Books", "Books.Shelf.Pair"]),
                ]
            )
            let classes: [(GitHub.Repository.Slug, Census.Repository.Class)] = [
                (slug("pair"), .atom), (slug("error"), .atom), (slug("eigen"), .atom), (slug("chart"), .composition),
                (slug("iso-1"), .standard), (books, .product),
            ]
            let placements = classes.map { repository, stated in
                Census.Placement(repository: repository, visibility: .public, archived: false, statement: .init(class: stated))
            }
            let found = try await database.withRollback { connection throws(ISO.`9075`.Error) -> [Census.Namesake] in
                let ingestion = try Census.Store<Database>.ingest(reading, on: connection)
                _ = try Census.Store<Database>.place(
                    .init(owners: [organization, books.owner], placements: placements, at: reading.at),
                    on: connection
                )
                return try Census.Rules<Database>.namesakes(of: ingestion.run, on: connection)
            }
            let expected: [Census.Namesake] = [
                .init(atom: "rule-codes/pair", repository: "acme/books", path: "Books.Shelf.Pair", kind: .struct),
                .init(atom: "rule-codes/pair", repository: "rule-codes/eigen", path: "Eigen.Pair", kind: .struct),
            ]
            let law = "a namesake is a public nested type named for an atom its package does not take; a support name, a standard's type and a type of a package that takes the atom are none"
            return found == expected ? [] : [.init(law: law, expected: "\(expected)", actual: "\(found)")]
        }
    }
#endif
