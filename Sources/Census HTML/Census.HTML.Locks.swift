#if HTML
    public import Census
    import Census_Routing
    public import HTML
    import Tagged

    extension Census.HTML {
        public struct Locks: Sendable {
            let summary: Swift.String
            let locks: Table

            public init(_ report: Census.Lock.Report) {
                let tests = report.locks.count(where: \.isInTests)
                summary =
                    Swift.String(report.locks.count - tests) + " stored locks are in sources and " + Swift.String(tests) + " in tests. "
                    + Swift.String(report.locks.count { !$0.isInTests && $0.reason.isEmpty })
                    + " of those in sources have no reason at their declaration. "
                    + Swift.String(report.unread.count) + " repositories are not read for their locks yet."
                locks = Table(
                    heads: ["Repository", "In", "Type", "Property", "Lock", "Reason"],
                    rows: report.locks.map { lock in
                        Row(
                            cells: [
                                lock.repository.underlying,
                                lock.isInTests ? "tests" : "sources",
                                lock.owner.description,
                                lock.name,
                                lock.type,
                                lock.reason,
                            ],
                            link: nil
                        )
                    },
                    numbers: []
                )
            }
        }
    }

    extension Census.HTML.Locks: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            locks
        }
    }
#endif
