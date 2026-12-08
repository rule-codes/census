#if HTML
    public import Census
    import Census_API
    import GitHub
    public import HTML
    import Tagged

    extension Census.HTML {
        /// Where repositories are held: one row per repository, with its owner, whether it is public, whether it is
        /// archived, the class it states and its depth in the latest run, each linked to the repository's page.
        public struct Placement: Sendable {
            let summary: Swift.String
            let table: Table

            public init(_ placements: [Census.Placement]) {
                summary = "\(placements.count) \(placements.count == 1 ? "repository" : "repositories")."
                table = Table(
                    heads: ["Repository", "Owner", "Visibility", "Archived", "Class", "Depth"],
                    rows: placements.map { placement in
                        let repository = Census.Repository.ID(placement.repository.description)
                        return Row(
                            cells: [
                                placement.repository.description,
                                placement.repository.owner.underlying,
                                placement.visibility.description,
                                placement.archived ? "archived" : "",
                                placement.class?.description ?? "",
                                placement.depth.map { Swift.String($0) } ?? "",
                            ],
                            link: (0, Census.Pages.address(worklist: repository))
                        )
                    }
                )
            }
        }
    }

    extension Census.HTML.Placement: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            table
        }
    }
#endif
