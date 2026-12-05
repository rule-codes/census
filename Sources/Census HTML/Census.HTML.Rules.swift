#if HTML
    public import Census
    import Census_API
    import Git
    public import HTML
    import Tagged

    extension Census.HTML {
        /// The lint by rule: the fleet's totals, each linked to the repositories that hold the rule, then the counts of
        /// each repository asked, each linked to the repository's page.
        public struct Rules: Sendable {
            let summary: Swift.String
            let totals: Table
            let counts: Table

            public init(_ rules: Census.Lint.Rules) {
                summary =
                    Swift.String(rules.totals.reduce(0) { $0 + Swift.Int(clamping: $1.findings) }) + " findings of "
                    + Swift.String(rules.totals.count) + " rules."
                totals = Table(
                    heads: ["Rule", "Tool", "Severity", "Findings", "Repositories"],
                    rows: rules.totals.map { total in
                        Row(
                            cells: [
                                total.rule, total.tool.description, total.severity.description,
                                Swift.String(Swift.Int(clamping: total.findings)), Swift.String(Swift.Int(clamping: total.repositories)),
                            ],
                            link: (0, Census.Pages.address(rules: nil, tool: total.tool, rule: total.rule))
                        )
                    }
                )
                counts = Table(
                    heads: ["Repository", "Tool", "Rule", "Severity", "Findings", "Head"],
                    rows: rules.counts.map { count in
                        Row(
                            cells: [
                                count.repository.underlying, count.tool.description, count.rule, count.severity.description,
                                Swift.String(Swift.Int(clamping: count.findings)), count.head.description,
                            ],
                            link: (0, Census.Pages.address(worklist: count.repository))
                        )
                    }
                )
            }
        }
    }

    extension Census.HTML.Rules: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            totals
            HTML.h2 { "By repository" }
            counts
        }
    }
#endif
