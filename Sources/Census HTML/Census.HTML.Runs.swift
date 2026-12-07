#if HTML
    public import Census
    import Census_API
    public import HTML
    import Tagged
    import Time

    extension Census.HTML {
        /// The runs stored, newest first, each linked to its work list.
        public struct Runs: Sendable {
            let summary: Swift.String
            let table: Table

            public init(_ runs: [Census.Run]) {
                summary = Swift.String(runs.count) + " runs, the newest first."
                table = Table(
                    heads: ["Run", "Name", "Read at"],
                    rows: runs.reversed().map { run in
                        Row(
                            cells: [Swift.String(run.id.underlying), run.name, Census.HTML.moment(run.at)],
                            link: (0, Census.Pages.address(worklist: nil, run: run.id))
                        )
                    }
                )
            }
        }
    }

    extension Census.HTML.Runs: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            table
        }
    }
#endif
