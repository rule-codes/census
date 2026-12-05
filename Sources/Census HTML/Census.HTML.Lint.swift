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
                summary = Swift.String(lint.reduce(0) { $0 + Swift.Int(clamping: $1.findings) }) + " findings in " + Swift.String(lint.count) + " counts."
                table = Table(
                    heads: ["Repository", "Tool", "Findings", "Commit"],
                    rows: lint.map { count in
                        Row(
                            cells: [count.repository.underlying, count.tool.rawValue, Swift.String(Swift.Int(clamping: count.findings)), count.commit.description],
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
