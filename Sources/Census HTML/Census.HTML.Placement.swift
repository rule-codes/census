#if HTML
    import Cardinal
    public import Census
    import Census_Routing
    import GitHub
    public import HTML
    import Tagged

    extension Census.HTML {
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
                                placement.depth.map { Swift.String(Swift.Int(clamping: $0)) } ?? "",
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
