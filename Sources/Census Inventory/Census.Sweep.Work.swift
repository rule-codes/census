#if Inventory
    public import Census
    public import GitHub
    public import JSON

    extension Census.Sweep {
        // UNFROZEN: A sweep's output; gains a field for each new check.
        public struct Work: Swift.Sendable {
            public var platform: Swift.String
            public var probe: Swift.Bool
            public var narrow: Swift.Bool
            public var partial: Swift.Bool
            public var run: Swift.String
            public var started: Swift.String
            public var finished: Swift.String
            public var rule: Swift.String
            public var plan: JSON
            public var heads: [JSON]
            public var results: [JSON]
            public var timings: [JSON]
            public var toolchains: [JSON]
            public var jobs: [GitHub.Workflow.Run.Job]
            public var lint: [JSON]
            public var allocations: [JSON]
            public var validate: [JSON]
            public var hops: [JSON]
            public var hidden: [JSON]
            public var readme: [JSON]
            public var interface: [JSON]
            public var coverage: [JSON]
            public var conformances: [JSON]
            public var settings: [JSON]
            public var expectations: [JSON]

            public init(
                platform: Swift.String,
                probe: Swift.Bool = false,
                narrow: Swift.Bool = false,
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
                hops: [JSON] = [],
                hidden: [JSON] = [],
                readme: [JSON] = [],
                interface: [JSON] = [],
                coverage: [JSON] = [],
                conformances: [JSON] = [],
                settings: [JSON] = [],
                expectations: [JSON] = []
            ) {
                self.platform = platform
                self.probe = probe
                self.narrow = narrow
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
                self.hidden = hidden
                self.readme = readme
                self.interface = interface
                self.coverage = coverage
                self.conformances = conformances
                self.settings = settings
                self.expectations = expectations
            }
        }
    }

    extension Census.Sweep.Work {
        public var kind: Swift.String { .init(kind: self) }

        public var outcomes: [JSON] { .init(outcomes: self) }

        public var scope: Swift.String { .init(scope: self) }

        public var tested: [Swift.String] { .init(tested: self) }

        public var lost: [JSON] { .init(lost: self) }

        var reported: [Swift.String: JSON] { .init(reported: self) }

        public var owners: [Swift.String: Swift.String] {
            var owners: [Swift.String: Swift.String] = [:]
            for head in heads where !Swift.String(head["owner"]).isEmpty { owners[Swift.String(head["name"])] = Swift.String(head["owner"]) }
            return owners
        }
    }

    extension Swift.String {
        init(kind work: Census.Sweep.Work) {
            self = work.probe ? "\(work.platform)-probe" : work.platform
        }

        public init(scope work: Census.Sweep.Work) {
            self = work.probe ? "probe" : work.narrow ? "narrow" : "whole"
        }
    }

    extension [Swift.String] {
        public init(tested work: Census.Sweep.Work) {
            let owners = work.owners
            self = Swift.Set((work.plan["parts"].array ?? []).flatMap { ($0["tested"].array ?? []).map { Swift.String($0) } }).map { name in
                owners[name].map { owner in "\(owner)/\(name)" } ?? name
            }.sorted()
        }
    }

    extension [JSON] {
        public init(outcomes work: Census.Sweep.Work) {
            let reported = work.reported
            let owners = work.owners
            var outcomes: [JSON] = []
            for part in work.plan["parts"].array ?? [] {
                let id = Swift.String(part["id"])
                for tested in part["tested"].array ?? [] {
                    let name = Swift.String(tested)
                    let owner = owners[name] ?? ""
                    outcomes.append(
                        reported["\(owner)/\(name)"]
                            ?? .object([
                                ("name", .string(name)),
                                ("owner", .string(owner)),
                                ("state", .string("notrun")),
                                ("detail", .string("its part (\(id)) ended without a result")),
                                ("part", .string(id)),
                            ])
                    )
                }
            }
            self = outcomes.sorted { Swift.String($0["name"]) < Swift.String($1["name"]) }
        }

        public init(lost work: Census.Sweep.Work) {
            let owners = work.owners
            let tested = Swift.Set(
                (work.plan["parts"].array ?? []).flatMap { ($0["tested"].array ?? []).map { Swift.String($0) } }.map { name in
                    "\(owners[name] ?? "")/\(name)"
                }
            )
            self = work.reported.filter { !tested.contains($0.key) || $0.key.hasPrefix("/") }.sorted { $0.key < $1.key }.map(\.value)
        }
    }

    extension [Swift.String: JSON] {
        init(reported work: Census.Sweep.Work) {
            var reported: [Swift.String: JSON] = [:]
            for result in work.results { reported["\(Swift.String(result["owner"]))/\(Swift.String(result["name"]))"] = result }
            self = reported
        }
    }
#endif
