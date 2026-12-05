#if HTML
    public import Census
    import Census_API
    public import HTML
    import Tagged

    extension Census.HTML {
        /// Findings: one row per finding, rule by rule, with links to each rule's findings alone.
        public struct Findings: Sendable {
            let rules: [Link]
            let table: Table

            public init(_ findings: [Census.Finding]) {
                rules = Census.Rule.allCases.map { rule in
                    Link(address: Census.Pages.address(findings: rule), label: rule.rawValue + " (" + Swift.String(findings.count { $0.rule == rule }) + ")")
                }
                table = Table(
                    heads: ["Rule", "Package", "Detail"],
                    rows: findings.map { finding in
                        Row(cells: [finding.rule.rawValue, finding.package.underlying, finding.detail], link: (1, Census.HTML.Worklist.address(of: finding.package)))
                    }
                )
            }
        }
    }

    extension Census.HTML.Findings: HTML.View {
        public var body: some HTML.View {
            HTML.ul {
                rules.map { rule in HTML.li { HTML.a(href: .init(value: rule.address)) { rule.label } } }
            }
            table
        }
    }
#endif
