#if Store
    import Census
    import Census_Rules

    extension Census.Query.Sweeping {
        struct Chunk {
            let header: Census.Sweep.Header
            var parts: Swift.Int = 0
            var results: [Census.Result] = []
            var lint: [Census.Lint] = []
            var rules: [Census.Lint.Count] = []
            var gates: [Census.Check] = []
            var counts: [Census.Allocation.Count] = []
            var uncounted: [Census.Allocation.Uncounted] = []
            var hops: [Census.Hop.Count] = []
            var hidden: [Census.Hidden.Count] = []
            var entries: [Census.Hidden.Entry] = []
            var loosenings: [Census.Loosening] = []

            init(_ header: Census.Sweep.Header) {
                self.header = header
            }

            mutating func append(_ part: Census.Sweep.Part) {
                parts += 1
                switch part {
                case .result(let result): results.append(result)

                case .lint(_, let counted, let ruled):
                    lint += counted
                    rules += ruled

                case .check(let check): gates.append(check)

                case .allocations(_, let lines, let declarations):
                    counts += lines
                    uncounted += declarations

                case .hops(_, let counted): hops += counted

                case .hidden(_, let counted, let found):
                    hidden += counted
                    entries += found

                case .loosenings(_, let found): loosenings += found
                }
            }

            var sweep: Census.Sweep {
                .init(
                    kind: header.kind,
                    run: header.run,
                    started: header.started,
                    at: header.at,
                    partial: header.partial,
                    rule: header.rule,
                    swift: header.swift,
                    image: header.image,
                    results: results,
                    lint: lint,
                    rules: rules,
                    gates: gates,
                    counts: counts,
                    uncounted: uncounted,
                    hops: hops,
                    hidden: hidden,
                    entries: entries,
                    loosenings: loosenings
                )
            }
        }
    }

    extension Census.Sweep.Part {
        var follows: Swift.Bool {
            switch self {
            case .allocations, .hops, .hidden: true
            case .result, .lint, .check, .loosenings: false
            }
        }
    }
#endif
