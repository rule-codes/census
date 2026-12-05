#if HTML
    public import Census
    import Census_API
    import Git
    public import HTML
    import Tagged

    extension Census.HTML {
        /// The latest lint counts: one row per repository and tool, each linked to the repository's page.
        public struct Lint: Sendable {
            let summary: Swift.String
            let table: Table

            public init(_ lint: [Census.Lint]) {
                summary =
                    Swift.String(lint.reduce(0) { $0 + Swift.Int(clamping: $1.findings) }) + " findings and "
                    + Swift.String(lint.reduce(0) { $0 + Swift.Int(clamping: $1.notes) }) + " notes in "
                    + Swift.String(lint.count { $0.measured }) + " counts; " + Swift.String(lint.count { !$0.measured }) + " not measured."
                table = Table(
                    heads: ["Repository", "Tool", "Findings", "Notes", "Head"],
                    rows: lint.map { count in
                        Row(
                            cells: [
                                count.repository.underlying, count.tool.description,
                                count.measured ? Swift.String(Swift.Int(clamping: count.findings)) : "not measured",
                                Swift.String(Swift.Int(clamping: count.notes)), count.head.description,
                            ],
                            link: (0, Census.Pages.address(worklist: count.repository))
                        )
                    }
                )
            }
        }
    }

    extension Census.HTML.Lint: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            table
        }
    }
#endif
