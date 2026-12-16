#if HTML
    public import Census
    import Census_Routing
    import Git
    public import HTML
    import Tagged

    extension Census.HTML {
        public struct Ready: Sendable {
            let summary: Swift.String
            let table: Table

            public init(_ ready: [Census.Readiness]) {
                summary =
                    Swift.String(ready.count(where: \.isReady)) + " of " + Swift.String(ready.count)
                    + " repositories are ready: at the head the census read last, their lint finds nothing, every platform check and allocations pass, and validate is green. A check passes when it is green, empty or off platform, or excepted while an exception whose issue is open excepts it."
                table = Table(
                    heads: ["Repository", "Ready", "Head", "Missing", "Exceptions"],
                    rows: ready.map { readiness in
                        Row(
                            cells: [
                                readiness.repository.underlying, readiness.isReady ? "yes" : "no", readiness.head?.description ?? "",
                                readiness.missing.joined(separator: "; "),
                                readiness.exceptions.map { "\($0.exception.kind): \($0.exception.issue) (\($0.state.map { "\($0)" } ?? "not read"))" }
                                    .joined(separator: "; "),
                            ],
                            link: (0, Census.Pages.address(worklist: readiness.repository))
                        )
                    }
                )
            }
        }
    }

    extension Census.HTML.Ready: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            table
        }
    }
#endif
