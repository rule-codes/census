#if Inventory
    public import Census
    public import GitHub
    public import JSON

    extension Census.Sweep {
        /// What the jobs of one sweep left behind, from which its record and its platform's state are written: the
        /// plan of its parts, the heads it read, each part's results, timings and toolchain, the jobs of its workflow
        /// run, and its lint results. A sweep of some repositories only (a probe) and one in which a part was
        /// cancelled or got no runner (partial) are written apart, as the record and the state say.
        public struct Work: Swift.Sendable {
            /// The record's platform, such as linux or linux-release.
            public var platform: Swift.String
            /// Whether it swept some repositories only.
            public var probe: Swift.Bool
            /// Whether a part was cancelled or got no runner.
            public var partial: Swift.Bool
            /// The address of the workflow run.
            public var run: Swift.String
            /// When it started and finished, in RFC 3339.
            public var started: Swift.String
            public var finished: Swift.String
            /// The commit of rule it ran; empty when it ran none.
            public var rule: Swift.String
            /// `{"parts": [{"id", "tested": [names], "members": [names], "files"}]}`.
            public var plan: JSON
            /// `[{"name", "sha"}]`, every head the sweep read.
            public var heads: [JSON]
            /// One object per repository a part reported on: `name`, `sha`, `state`, `detail`, `part` and more.
            public var results: [JSON]
            /// One object per part that timed itself: `part` and its seconds.
            public var timings: [JSON]
            /// One object per part: `part`, the `swift` line it printed and the `image` it ran on.
            public var toolchains: [JSON]
            /// The jobs of the workflow run.
            public var jobs: [GitHub.Workflow.Run.Job]
            /// One object per repository the lint read: `name`, `sha`, `measured`, `findings` and more.
            public var lint: [JSON]
            /// One object per repository whose allocations were counted: `name`, `sha`, `state`, `detail`, and the
            /// `lines` `rule codes allocations --count --json` printed.
            public var allocations: [JSON]
            /// One object per repository `package validate` checked: `name`, `sha`, `state` and `detail`.
            public var validate: [JSON]
            /// One object per repository whose hops were counted on macOS: `name`, `sha`, `state`, `detail`, and the
            /// `functions`, `switches`, `spawns`, `unknown` and `neither` `rule codes hops --json` printed.
            public var hops: [JSON]

            public init(
                platform: Swift.String,
                probe: Swift.Bool = false,
                partial: Swift.Bool = false,
                run: Swift.String,
                started: Swift.String,
                finished: Swift.String,
                rule: Swift.String = "",
                plan: JSON,
                heads: [JSON],
                results: [JSON] = [],
                timings: [JSON] = [],
                toolchains: [JSON] = [],
                jobs: [GitHub.Workflow.Run.Job] = [],
                lint: [JSON] = [],
                allocations: [JSON] = [],
                validate: [JSON] = [],
                hops: [JSON] = []
            ) {
                self.platform = platform
                self.probe = probe
                self.partial = partial
                self.run = run
                self.started = started
                self.finished = finished
                self.rule = rule
                self.plan = plan
                self.heads = heads
                self.results = results
                self.timings = timings
                self.toolchains = toolchains
                self.jobs = jobs
                self.lint = lint
                self.allocations = allocations
                self.validate = validate
                self.hops = hops
            }
        }
    }

    extension Census.Sweep.Work {
        /// The folder of its record under `records/`: the platform, with `-probe` for a probe.
        public var kind: Swift.String { probe ? "\(platform)-probe" : platform }

        /// Every repository the plan tested, by name, with its part's result; a repository no part reported on was
        /// not run, because its part ended or was cancelled.
        public var outcomes: [JSON] { .init(outcomes: self) }
    }

    extension [JSON] {
        /// The outcomes of `work`: see ``Census/Sweep/Work/outcomes``.
        public init(outcomes work: Census.Sweep.Work) {
            var reported: [Swift.String: JSON] = [:]
            for result in work.results { reported[Swift.String(result["name"])] = result }
            var outcomes: [JSON] = []
            for part in work.plan["parts"].array ?? [] {
                let id = Swift.String(part["id"])
                for tested in part["tested"].array ?? [] {
                    let name = Swift.String(tested)
                    outcomes.append(
                        reported[name]
                            ?? .object([
                                ("name", .string(name)),
                                ("state", .string("notrun")),
                                ("detail", .string("its part (\(id)) ended without a result")),
                                ("part", .string(id)),
                            ])
                    )
                }
            }
            self = outcomes.sorted { Swift.String($0["name"]) < Swift.String($1["name"]) }
        }
    }
#endif
