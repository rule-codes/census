#if HTML
    import Cardinal
    public import Census
    import Census_Routing
    public import HTML
    import Tagged

    extension Census.HTML {
        // UNFROZEN: A page's parts; they change with the page.
        public struct Settled: Sendable {
            let summary: Swift.String
            let types: Table

            public init(_ settled: [Census.Settled]) {
                let repositories = Swift.Set(settled.map(\.repository)).count
                summary =
                    Swift.String(settled.count) + " public types in " + Swift.String(repositories) + " libraries are not frozen, and kept "
                    + "their layout over " + Swift.String(Census.Settled.heads) + " heads or more. Each is a question: freeze it, "
                    + "or say with a `// UNFROZEN:` comment why it stays open."
                types = Table(
                    heads: ["Repository", "Type", "Kind", "Heads", "Layout"],
                    rows: settled.map { entry in
                        Row(
                            cells: [entry.repository.underlying, entry.path.description, entry.kind.rawValue, Swift.String(Swift.Int(clamping: entry.heads)), entry.layout],
                            link: (0, Census.Pages.address(settled: entry.repository))
                        )
                    },
                    numbers: [3]
                )
            }
        }
    }

    extension Census.HTML.Settled: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            types
        }
    }
#endif
