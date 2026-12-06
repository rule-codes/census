#if Inventory
    public import Census
    public import GitHub
    import IETF_RFC_3339
    public import JSON

    extension JSON {
        /// The record of the sweep `work` describes, as the census reads it (``Census/Sweep/init(parsing:organization:)``):
        /// its `platform`, `run`, `started`, `finished`, `partial`, `rule`, `swift` and `image`, its `jobs`, the
        /// `counts` of its outcomes by state, the `heads` it read, its `parts` with their timings and their jobs'
        /// times, its `results` (``Census/Sweep/Work/outcomes``) and its `lint`. The toolchain is the first part's
        /// that names one. A job whose name ends in a part's id in parentheses, `sweep / Part (linux-1)`, is that
        /// part's job.
        public init(record work: Census.Sweep.Work) {
            let outcomes = work.outcomes
            let jobs = work.jobs.map(JSON.init(job:))
            let parts: [JSON] = (work.plan["parts"].array ?? []).map { part in
                let id = Swift.String(part["id"])
                var row: [(Swift.String, JSON)] = [
                    ("id", part["id"]),
                    ("tested", .number(part["tested"].array?.count ?? 0)),
                    ("members", .number(part["members"].array?.count ?? 0)),
                    ("files", part["files"]),
                ]
                if let timing = work.timings.first(where: { Swift.String($0["part"]) == id }) {
                    row = Self.merged(row, timing.object?.map { ($0.key, $0.value) } ?? [])
                }
                let job = jobs.first { Swift.String($0["part"]) == id }
                row = Self.merged(row, ["queued", "started", "completed", "conclusion"].map { ($0, job?[$0] ?? .null) })
                return .object(row.filter { $0.0 != "part" })
            }
            var counts: [Swift.String: Swift.Int] = [:]
            for outcome in outcomes { counts[Swift.String(outcome["state"]), default: 0] += 1 }
            func first(_ key: Swift.String) -> Swift.String {
                work.toolchains.lazy.map { Swift.String($0[key]) }.first { !$0.isEmpty } ?? ""
            }
            self = .object([
                ("platform", .string(work.platform)),
                ("run", .string(work.run)),
                ("started", .string(work.started)),
                ("finished", .string(work.finished)),
                ("partial", .bool(work.partial)),
                ("rule", .string(work.rule)),
                ("swift", .string(first("swift"))),
                ("image", .string(first("image"))),
                ("jobs", .array(jobs)),
                ("counts", .object(counts.keys.sorted().map { ($0, .number(counts[$0] ?? 0)) })),
                ("heads", .object(work.heads.map { (Swift.String($0["name"]), $0["sha"]) })),
                ("parts", .array(parts)),
                ("results", .array(outcomes)),
                ("lint", .init(lint: work.lint)),
            ])
        }

        /// A job of the run as the record keeps it: `name`, `queued`, `started`, `completed` in RFC 3339 or null,
        /// `conclusion` and `runner` or null, and the `part` its name ends in, or null.
        public init(job: GitHub.Workflow.Run.Job) {
            self = .object([
                ("name", .string(job.name)),
                ("queued", job.queued.map { .string($0.description) } ?? .null),
                ("started", job.started.map { .string($0.description) } ?? .null),
                ("completed", job.completed.map { .string($0.description) } ?? .null),
                ("conclusion", job.conclusion.map { .string($0.rawValue) } ?? .null),
                ("runner", job.runner.map(JSON.string) ?? .null),
                ("part", Self.part(of: job.name).map(JSON.string) ?? .null),
            ])
        }

        /// The lint of a record: how many `repositories` it read and `measured`, the sum of their `findings`, how many
        /// had a `package_status` other than 0 (`package_failed`), and the `results`, by name.
        public init(lint results: [JSON]) {
            var findings = 0
            for result in results {
                for (_, count) in result["findings"].object ?? [] { findings += Swift.Int(count) ?? 0 }
            }
            self = .object([
                ("repositories", .number(results.count)),
                ("measured", .number(results.count { Swift.Bool($0["measured"]) == true })),
                ("findings", .number(findings)),
                ("package_failed", .number(results.count { Swift.Int($0["package_status"]) != 0 })),
                ("results", .array(results.sorted { Swift.String($0["name"]) < Swift.String($1["name"]) })),
            ])
        }

        /// The state of the platform after the sweep `work` describes, whose record is at `file` under the branch:
        /// unless the sweep was partial, the `heads` it read and when it `started`; the `record`; each repository it
        /// found green, with its `sha` and the `run`, under `green`; and each repository the lint read under `lint`,
        /// as its head and the commit of rule that linted it. A probe changes no state: its state is `state` as it
        /// was. A state that is no object starts empty.
        public init(state: JSON, after work: Census.Sweep.Work, record file: Swift.String) {
            guard !work.probe else {
                self = state
                return
            }
            var members = state.object?.map { ($0.key, $0.value) } ?? [("heads", .object([])), ("green", .object([]))]
            if !work.partial {
                members = Self.merged(members, [
                    ("heads", .object(work.heads.map { (Swift.String($0["name"]), $0["sha"]) })),
                    ("started", .string(work.started)),
                ])
            }
            members = Self.merged(members, [("record", .string(file))])
            let green: [(Swift.String, JSON)] = work.outcomes
                .filter { Swift.String($0["state"]) == "green" }
                .map { (Swift.String($0["name"]), .object([("sha", $0["sha"]), ("run", .string(work.run))])) }
            members = Self.merged(members, [("green", .object(Self.merged(Self.members(members, "green"), green)))])
            if !work.lint.isEmpty {
                let linted: [(Swift.String, JSON)] = work.lint.map {
                    (Swift.String($0["name"]), .string("\(Swift.String($0["sha"])) \(work.rule)"))
                }
                members = Self.merged(members, [("lint", .object(Self.merged(Self.members(members, "lint"), linted)))])
            }
            self = .object(members)
        }

        /// The members of `object` with each of `members` set: a key it holds keeps its place, a new key comes last.
        static func merged(_ object: [(Swift.String, JSON)], _ members: [(Swift.String, JSON)]) -> [(Swift.String, JSON)] {
            var result = object
            for (key, value) in members {
                if let index = result.firstIndex(where: { $0.0 == key }) {
                    result[index].1 = value
                } else {
                    result.append((key, value))
                }
            }
            return result
        }

        /// The members of the object under `key` among `members`; none when there is no object there.
        static func members(_ members: [(Swift.String, JSON)], _ key: Swift.String) -> [(Swift.String, JSON)] {
            members.first { $0.0 == key }?.1.object?.map { ($0.key, $0.value) } ?? []
        }

        /// The part a job's name ends in, in parentheses with no comma: `linux-1` of `sweep / Part (linux-1)`.
        static func part(of name: Swift.String) -> Swift.String? {
            guard name.hasSuffix(")"), let open = name.lastIndex(of: "(") else { return nil }
            let part = name[name.index(after: open)..<name.index(before: name.endIndex)]
            guard !part.isEmpty, !part.contains(","), !part.contains("("), !part.contains(")") else { return nil }
            return Swift.String(part)
        }
    }
#endif
