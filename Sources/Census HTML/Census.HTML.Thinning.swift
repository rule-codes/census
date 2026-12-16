#if HTML
    import Cardinal
    public import Census
    import Census_Routing
    public import HTML
    import Tagged

    extension Census.HTML {
        public struct Thinning: Sendable {
            let summary: Swift.String
            let repositories: Table
            let imports: Table

            public init(_ thinning: Census.Thinning) {
                summary =
                    Swift.String(thinning.repositories.count) + " top-heavy repositories, "
                    + Swift.String(thinning.imports.count) + " repeated low-level imports."
                repositories = Table(
                    heads: ["Repository", "Class", "Root lines", "Leaf lines", "Root targets", "Leaf targets", "Signal"],
                    rows: thinning.repositories.map { entry in
                        Row(
                            cells: [
                                entry.repository.underlying,
                                entry.class.rawValue,
                                Swift.String(Swift.Int(clamping: entry.root.lines)),
                                Swift.String(Swift.Int(clamping: entry.leaf.lines)),
                                Swift.String(Swift.Int(clamping: entry.root.targets)),
                                Swift.String(Swift.Int(clamping: entry.leaf.targets)),
                                entry.signal,
                            ],
                            link: (0, Census.Pages.address(worklist: entry.repository))
                        )
                    }
                )
                imports = Table(
                    heads: ["Module", "Kind", "Depth", "Repositories", "Targets", "Files"],
                    rows: thinning.imports.map { entry in
                        Row(
                            cells: [
                                entry.module,
                                entry.kind.rawValue,
                                entry.depth.map { Swift.String(Swift.Int(clamping: $0)) } ?? "",
                                entry.repositories.map(\.underlying).joined(separator: ", "),
                                Swift.String(Swift.Int(clamping: entry.targets)),
                                Swift.String(Swift.Int(clamping: entry.files)),
                            ],
                            link: nil
                        )
                    }
                )
            }
        }
    }

    extension Census.HTML.Thinning: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            HTML.h2 { "Top-heavy repositories" }
            repositories
            HTML.h2 { "Repeated low-level imports" }
            imports
        }
    }
#endif
