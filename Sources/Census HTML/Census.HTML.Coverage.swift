#if HTML
    import Cardinal
    public import Census
    import Git
    public import HTML
    import Path
    import HTML_CSS
    import Tagged

    extension Census.HTML {
        // UNFROZEN: A page's parts; they change with the page.
        public struct Coverage: Sendable {
            let summary: Swift.String
            let table: Table

            public init(_ coverage: Census.Coverage) {
                summary =
                    coverage.state.rawValue + ": " + Swift.String(coverage.executed) + " of "
                    + Swift.String(coverage.executed + coverage.never) + " functions executed, "
                    + Swift.String(Swift.Int(clamping: coverage.lines.executed)) + " of " + Swift.String(Swift.Int(clamping: coverage.lines.total)) + " lines; "
                    + Swift.String(coverage.absent) + " public declarations absent on this platform"
                    + (coverage.passed ? "" : "; the tests failed") + ". Read by rule codes coverage from "
                    + coverage.repository.underlying + " at " + coverage.head.description
                    + (coverage.platform.isEmpty ? "" : " on " + coverage.platform) + "."
                let order: [Census.Coverage.Function.State] = [.never, .absent, .executed]
                table = Table(
                    heads: ["Target", "Function", "State", "Count", "File", "Line"],
                    rows: order.flatMap { state in
                        coverage.functions.filter { $0.state == state }.map { function in
                            Row(
                                cells: [
                                    function.target, function.name, function.state.rawValue, Swift.String(Swift.Int(clamping: function.count)),
                                    function.file?.string ?? "", function.state == .absent ? "" : Swift.String(function.line.underlying),
                                ],
                                link: nil
                            )
                        }
                    },
                    numbers: [3, 5]
                )
            }
        }
    }

    extension Census.HTML.Coverage: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }.class(HTML.Site.Class.lead)
            table
        }
    }
#endif
