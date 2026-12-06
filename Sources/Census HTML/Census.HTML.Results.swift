#if HTML
    import Cardinal
    public import Census
    import Census_API
    import Git
    public import HTML
    import Tagged
    import Time

    extension Census.HTML {
        /// The results of one repository, newest first, then its days.
        public struct Results: Sendable {
            let summary: Swift.String
            let table: Table

            public init(_ results: [Census.Result]) {
                summary =
                    Census.Check.State.allCases.map { state in Swift.String(results.count { $0.state == state }) + " " + state.description }
                    .joined(separator: ", ") + ", in the last 14 days."
                func number(_ value: Cardinal?) -> Swift.String { value.map { Swift.String(Swift.Int(clamping: $0)) } ?? "" }
                table = Table(
                    heads: ["Repository", "Kind", "State", "Reason", "Finished (seconds since 1970)", "Tests", "Test seconds", "Seconds", "Head", "Detail"],
                    rows: results.map { result in
                        Row(
                            cells: [
                                result.repository.underlying, result.kind.description, result.state.description,
                                result.reason?.description ?? "", Swift.String(result.at.seconds), number(result.tests),
                                number(result.testSeconds), number(result.seconds), result.head.description, result.detail,
                            ],
                            link: (0, Census.Pages.address(worklist: result.repository))
                        )
                    }
                )
            }
        }
    }

    extension Census.HTML.Results: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            table
        }
    }
#endif
