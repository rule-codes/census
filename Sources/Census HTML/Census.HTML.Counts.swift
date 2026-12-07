#if HTML
    public import Census
    import Census_API
    import Git
    public import HTML
    import Tagged

    extension Census.HTML {
        /// The allocation counts: one row per repository with its calls counted, held and over and its declarations not
        /// counted; then the declarations not counted by repository and reason; then every call counted.
        public struct Counts: Sendable {
            let summary: Swift.String
            let repositories: Table
            let reasons: Table
            let calls: Table

            public init(_ allocations: Census.Allocations) {
                let counts = allocations.counts
                let uncounted = allocations.uncounted
                summary =
                    Swift.String(counts.count) + " calls counted: " + Swift.String(counts.count(where: \.held)) + " held, "
                    + Swift.String(counts.count { !$0.held }) + " over; " + Swift.String(uncounted.count)
                    + " declarations not counted."
                var names: [Census.Repository.ID] = []
                for name in counts.map(\.repository) + uncounted.map(\.repository) where !names.contains(name) { names.append(name) }
                names.sort { $0.underlying.utf8.lexicographicallyPrecedes($1.underlying.utf8) }
                repositories = Table(
                    heads: ["Repository", "Counted", "Held", "Over", "Not counted", "Head"],
                    rows: names.map { name in
                        let own = counts.filter { $0.repository == name }
                        let left = uncounted.filter { $0.repository == name }
                        return Row(
                            cells: [
                                name.underlying, Swift.String(own.count), Swift.String(own.count(where: \.held)),
                                Swift.String(own.count { !$0.held }), Swift.String(left.count),
                                (own.first?.head ?? left.first?.head)?.description ?? "",
                            ],
                            link: (0, Census.Pages.address(counts: name))
                        )
                    }
                )
                var byReason: [(Census.Repository.ID, Swift.String, Swift.Int)] = []
                for each in uncounted {
                    if let index = byReason.firstIndex(where: { $0.0 == each.repository && $0.1 == each.reason }) {
                        byReason[index].2 += 1
                    } else {
                        byReason.append((each.repository, each.reason, 1))
                    }
                }
                reasons = Table(
                    heads: ["Repository", "Reason", "Declarations"],
                    rows: byReason.map { Row(cells: [$0.0.underlying, $0.1, Swift.String($0.2)], link: (0, Census.Pages.address(counts: $0.0))) }
                )
                calls = Table(
                    heads: ["Repository", "Target", "Call", "Count", "Expected", "State"],
                    rows: counts.map { count in
                        Row(
                            cells: [
                                count.repository.underlying, count.target, count.call, Swift.String(Swift.Int(clamping: count.count)),
                                Swift.String(Swift.Int(clamping: count.expected)), count.held ? "held" : "over",
                            ],
                            link: (0, Census.Pages.address(counts: count.repository))
                        )
                    }
                )
            }
        }
    }

    extension Census.HTML.Counts: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            repositories
            HTML.h2 { "Not counted, by reason" }
            reasons
            HTML.h2 { "Calls" }
            calls
        }
    }
#endif
