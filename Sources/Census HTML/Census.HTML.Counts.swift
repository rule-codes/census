#if HTML
    public import Census
    import Cardinal
    import Census_Routing
    import Git
    public import HTML
    import Tagged

    extension Census.HTML {
        public struct Counts: Sendable {
            let summary: Swift.String
            let repositories: Table
            let reasons: Table
            let calls: Table
            let hops: Table
            let hidden: Table
            let entries: Table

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
                hops = Table(
                    heads: ["Repository", "Functions", "Can change executor", "Start a task", "Unknown", "Neither", "Head"],
                    rows: allocations.hops.map { count in
                        Row(
                            cells: [
                                count.repository.underlying, Swift.String(Swift.Int(clamping: count.functions)),
                                Swift.String(Swift.Int(clamping: count.switches)), Swift.String(Swift.Int(clamping: count.spawns)),
                                Swift.String(Swift.Int(clamping: count.unknown)), Swift.String(Swift.Int(clamping: count.neither)),
                                count.head.description,
                            ],
                            link: (0, Census.Pages.address(counts: count.repository))
                        )
                    }
                )
                hidden = Table(
                    heads: ["Repository", "Functions", "Hidden"] + Census.Hidden.Sources.names.map { $0.prefix(1).uppercased() + $0.dropFirst() }
                        + ["Unknown", "Clean", "Head"],
                    rows: allocations.hidden.map { count in
                        Row(
                            cells: [
                                count.repository.underlying, Swift.String(Swift.Int(clamping: count.functions)),
                                Swift.String(Swift.Int(clamping: count.hidden)),
                            ] + [Cardinal](count.sources).map { Swift.String(Swift.Int(clamping: $0)) } + [
                                Swift.String(Swift.Int(clamping: count.unknown)), Swift.String(Swift.Int(clamping: count.clean)),
                                count.head.description,
                            ],
                            link: (0, Census.Pages.address(counts: count.repository))
                        )
                    }
                )
                entries = Table(
                    heads: ["Repository", "Function", "Reads", "Lines"],
                    rows: allocations.entries.map { entry in
                        Row(
                            cells: [
                                entry.repository.underlying, entry.function, entry.sources.joined(separator: ", "),
                                entry.lines.joined(separator: " "),
                            ],
                            link: (0, Census.Pages.address(counts: entry.repository))
                        )
                    }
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
            HTML.h2 { "Hops" }
            HTML.p {
                "The Swift functions of each package's release build on macOS that can change executor, start a task, reach code the count cannot see, or do neither (rule codes hops)."
            }
            hops
            HTML.h2 { "Hidden dependencies" }
            HTML.p {
                "The Swift functions of each package's release build on macOS, with its default traits, that read state no parameter gives them: a task local, global storage, the clock, randomness, the environment, files, the network or other processes (rule codes hidden). A global constant read lazily counts as global storage, so the count is an upper bound. An integration behind a trait that is not enabled by default is not compiled, so not counted."
            }
            hidden
            if !entries.rows.isEmpty {
                HTML.h2 { "Where hidden dependencies come in" }
                entries
            }
        }
    }
#endif
