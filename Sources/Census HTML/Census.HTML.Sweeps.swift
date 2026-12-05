#if HTML
    import Cardinal
    public import Census
    import Census_API
    public import HTML
    import Tagged
    import Time

    extension Census.HTML {
        /// The sweeps kept, newest first, each linked to its own page; for one sweep also its jobs and lint totals.
        public struct Sweeps: Sendable {
            let summary: Swift.String
            let table: Table
            let jobs: Table
            let totals: Table

            public init(_ sweeps: Census.Sweeps) {
                summary =
                    Swift.String(sweeps.sweeps.count) + " sweeps, the newest first. The database holds "
                    + (sweeps.database.map { Swift.String(Swift.Int(clamping: $0)) + " bytes." } ?? "an unknown number of bytes.")
                func seconds(_ value: Swift.Int64?) -> Swift.String { value.map { Swift.String($0) } ?? "" }
                table = Table(
                    heads: [
                        "Sweep", "Kind", "Finished (seconds since 1970)", "Partial", "Results", "Green", "Red", "Runner seconds",
                        "Wait seconds", "Swift", "Image", "Rule", "Run",
                    ],
                    rows: sweeps.sweeps.map { sweep in
                        Row(
                            cells: [
                                Swift.String(sweep.id.underlying), sweep.kind.description, Swift.String(sweep.at.seconds),
                                sweep.partial ? "partial" : "whole", Swift.String(Swift.Int(clamping: sweep.results)),
                                Swift.String(Swift.Int(clamping: sweep.green)), Swift.String(Swift.Int(clamping: sweep.red)),
                                seconds(sweep.runnerSeconds), seconds(sweep.waitSeconds), sweep.swift, sweep.image, sweep.rule, sweep.run,
                            ],
                            link: (0, Census.Pages.address(sweeps: nil, sweep: sweep.id))
                        )
                    }
                )
                let one = sweeps.sweeps.count == 1 ? sweeps.sweeps[0] : nil
                func number(_ value: Cardinal?) -> Swift.String { value.map { Swift.String(Swift.Int(clamping: $0)) } ?? "" }
                jobs = Table(
                    heads: ["Job", "Part", "Tested", "Members", "Build seconds", "Test seconds", "Rounds", "Seconds", "Wait seconds", "Runner seconds", "Conclusion"],
                    rows: (one?.jobs ?? []).map { job in
                        Row(
                            cells: [
                                job.name, job.part ?? "", number(job.tested), number(job.members), number(job.buildSeconds),
                                number(job.testSeconds), number(job.rounds), number(job.seconds), seconds(job.waitSeconds),
                                seconds(job.runnerSeconds), job.conclusion,
                            ],
                            link: nil
                        )
                    }
                )
                totals = Table(
                    heads: ["Rule", "Tool", "Severity", "Findings", "Repositories"],
                    rows: (one?.totals ?? []).map { total in
                        Row(
                            cells: [
                                total.rule, total.tool.description, total.severity.description,
                                Swift.String(Swift.Int(clamping: total.findings)), Swift.String(Swift.Int(clamping: total.repositories)),
                            ],
                            link: (0, Census.Pages.address(rules: nil, tool: total.tool, rule: total.rule))
                        )
                    }
                )
            }
        }
    }

    extension Census.HTML.Sweeps: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            table
            HTML.h2 { "Jobs" }
            jobs
            HTML.h2 { "Lint totals" }
            totals
        }
    }
#endif
