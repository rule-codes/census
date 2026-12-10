#if Store && Rules
    public import Census
    import Census_Rules
    import Census_Store
    import GitHub
    import Package
    import Path
    public import ISO_9075_Call_Level_Interface
    import Tagged
    import Time

    extension Census.Laws {
        public static func roles<Database: ISO.`9075`.Database>(
            on database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            let books = GitHub.Repository.Slug(owner: "acme", name: "books")
            let tool = GitHub.Repository.Slug(owner: "acme", name: "tool")
            let reading = Census.Run.Reading(
                name: "roles",
                at: .init(secondsSinceUnixEpoch: 1_795_000_000),
                revisions: [
                    library(.atom, "lock", products: ["Lock"], targets: ["Lock"], types: ["Lock"]),
                    library(.composition, "chart", products: ["Chart"], targets: ["Chart"], types: ["Chart", "Chart.Lock", "Lock"]),
                    library(.standard, "iso-1", products: ["ISO 1"], targets: ["ISO 1"], types: ["ISO.1"]),
                    .invented(organization: books.owner, name: books.name, class: .product, products: ["Books"], targets: ["Books"], types: ["Books", "Lock"]),
                    .invented(organization: tool.owner, name: tool.name, class: .control, products: ["Tool"], targets: ["Tool"], types: ["Lock"]),
                ]
            )
            let classes: [(GitHub.Repository.Slug, Census.Repository.Class)] = [
                (slug("lock"), .atom), (slug("chart"), .composition), (slug("iso-1"), .standard), (books, .product), (tool, .control),
            ]
            let placements = classes.map { repository, stated in
                Census.Placement(repository: repository, visibility: .public, archived: false, statement: .init(class: stated))
            }
            let found = try await database.withRollback { connection throws(ISO.`9075`.Error) -> [Census.Role] in
                let ingestion = try Census.Store<Database>.ingest(reading, on: connection)
                _ = try Census.Store<Database>.place(
                    .init(owners: [organization, books.owner, tool.owner], placements: placements, at: reading.at),
                    on: connection
                )
                return try Census.Rules<Database>.roles(of: ingestion.run, on: connection)
            }
            let expected: [Census.Role] = [
                .init(holder: "rule-codes/chart", class: .composition),
                .init(holder: "rule-codes/iso-1", class: .standard),
                .init(
                    holder: "rule-codes/lock",
                    class: .atom,
                    others: [
                        .init(repository: "acme/books", path: "Lock", kind: .struct),
                        .init(repository: "rule-codes/chart", path: "Lock", kind: .struct),
                    ]
                ),
            ]
            let law =
                "a role is a placed library, by name; its others are the public top-level types of its concept that another library or a downstream repository declares; a nested type and a type of a repository that is neither are none"
            return found == expected ? [] : [.init(law: law, expected: "\(expected)", actual: "\(found)")]
        }
    }
#endif
