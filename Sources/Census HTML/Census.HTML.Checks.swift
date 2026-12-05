#if HTML
    public import Census
    import Census_API
    import Git
    public import HTML
    import Tagged
    import Time

    extension Census.HTML {
        /// The latest checks: one row per repository and kind, each linked to the repository's page.
        public struct Checks: Sendable {
            let summary: Swift.String
            let table: Table

            public init(_ checks: [Census.Check]) {
                summary =
                    Census.Check.State.allCases.map { state in Swift.String(checks.count { $0.state == state }) + " " + state.description }
                    .joined(separator: ", ") + "."
                table = Table(
                    heads: ["Repository", "Kind", "State", "Since (seconds since 1970)", "Head", "Detail"],
                    rows: checks.map { check in
                        Row(
                            cells: [check.repository.underlying, check.kind.description, check.state.description, Swift.String(check.since.seconds), check.head.description, check.detail],
                            link: (0, Census.Pages.address(worklist: check.repository))
                        )
                    }
                )
            }
        }
    }

    extension Census.HTML.Checks: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            table
        }
    }
#endif
