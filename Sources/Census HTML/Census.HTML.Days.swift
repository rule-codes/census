#if HTML
    import Cardinal
    public import Census
    import Census_API
    import Git
    public import HTML
    import Tagged
    import Time

    extension Census.HTML {
        /// The days of one repository, newest first.
        public struct Days: Sendable {
            let summary: Swift.String
            let table: Table

            public init(_ days: [Census.Result.Day]) {
                summary = Swift.String(days.count) + " days, the newest first."
                func number(_ value: Cardinal?) -> Swift.String { value.map { Swift.String(Swift.Int(clamping: $0)) } ?? "" }
                table = Table(
                    heads: ["Day", "Repository", "Kind", "Sweeps", "Green", "Red", "Median test seconds", "Longest test seconds"],
                    rows: days.map { day in
                        Row(
                            cells: [
                                Census.Result.Day.date(day.day), day.repository.underlying, day.kind.description, number(day.sweeps),
                                number(day.green), number(day.red), number(day.median), number(day.longest),
                            ],
                            link: (1, Census.Pages.address(worklist: day.repository))
                        )
                    }
                )
            }
        }
    }

    extension Census.HTML.Days: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            table
        }
    }
#endif
