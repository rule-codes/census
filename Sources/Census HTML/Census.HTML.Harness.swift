#if HTML
    public import Census
    import Census_API
    import Git
    public import HTML
    import Tagged

    extension Census.HTML {
        /// The latest results of the harness: one row per repository and tool, each linked to the repository's page. A
        /// kept change is a patch of its run, in the repository only once it was applied there.
        public struct Harness: Sendable {
            let summary: Swift.String
            let table: Table

            public init(_ harness: [Census.Harness.Result]) {
                let kept = harness.filter { $0.verdict == "kept" }
                summary =
                    Swift.String(harness.count) + " results: " + Swift.String(kept.count) + " kept, "
                    + Swift.String(harness.count { $0.verdict == "discarded" }) + " discarded, "
                    + Swift.String(harness.count { $0.verdict == "unchanged" }) + " unchanged. The kept changes take "
                    + Swift.String(kept.reduce(0) { $0 + Swift.Int(clamping: $1.before) }) + " findings to "
                    + Swift.String(kept.reduce(0) { $0 + Swift.Int(clamping: $1.after) })
                    + "; a kept change is in its repository once it was applied there."
                table = Table(
                    heads: ["Repository", "Tool", "Verdict", "Before", "After", "Reason", "Head"],
                    rows: harness.map { result in
                        Row(
                            cells: [
                                result.repository.underlying, result.tool, result.verdict,
                                Swift.String(Swift.Int(clamping: result.before)), Swift.String(Swift.Int(clamping: result.after)),
                                result.reason, result.head.description,
                            ],
                            link: (0, Census.Pages.address(worklist: result.repository))
                        )
                    }
                )
            }
        }
    }

    extension Census.HTML.Harness: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            table
        }
    }
#endif
