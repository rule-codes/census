#if Inventory
    import Cardinal
    public import Census
    import Git
    public import GitHub
    import IETF_RFC_3339
    import JSON
    import Tagged
    import Time

    extension Census.Sweep {
        public init(parsing bytes: [Swift.UInt8], organization: GitHub.Owner.Login) throws(Census.Inventory.Error) {
            let record: JSON
            do throws(JSON.Error) {
                record = try JSON.parse(Swift.String(decoding: bytes, as: Swift.UTF8.self))
            } catch {
                throw .sweep("\(error)")
            }
            guard record.isObject else { throw .sweep("not an object") }
            let platform = Swift.String(record["platform"])
            guard let kind = Census.Check.Kind(rawValue: platform), kind.isPlatform else { throw .sweep("no platform this census knows: \(platform)") }
            let run = Swift.String(record["run"])
            guard !run.isEmpty else { throw .sweep("no run") }
            let at: Time.Instant
            do throws(IETF.RFC.`3339`.DateTime.Error) {
                at = Time.Instant(try IETF.RFC.`3339`.DateTime(Swift.String(record["finished"])))
            } catch {
                throw .sweep("finished is no RFC 3339 time: \(error)")
            }
            func repository(_ result: JSON) -> Census.Repository.ID? {
                Self.repository(Swift.String(result["name"]), owner: Swift.String(result["owner"]), organization: organization)
            }
            let results: [Census.Result] = (record["results"].array ?? []).compactMap { result in
                guard
                    let repository = repository(result),
                    let head = Git.Object.ID(rawValue: Swift.String(result["sha"])),
                    let state = Census.Check.State(rawValue: Swift.String(result["state"]))
                else { return nil }
                return .init(
                    repository: repository,
                    head: head,
                    kind: kind,
                    state: state,
                    reason: Census.Result.Reason(rawValue: Swift.String(result["reason"])),
                    detail: Swift.String(result["detail"]),
                    tests: Self.cardinal(result["tests"]),
                    testSeconds: Self.cardinal(result["test_seconds"]),
                    seconds: Self.cardinal(result["seconds"]),
                    run: run,
                    at: at
                )
            }
            var lint: [Census.Lint] = []
            var rules: [Census.Lint.Count] = []
            for result in record["lint"]["results"].array ?? [] {
                guard
                    let repository = repository(result),
                    let head = Git.Object.ID(rawValue: Swift.String(result["sha"]))
                else { continue }
                let named = result["unmeasured_tools"].array
                let unmeasured = Swift.Set((named ?? []).map { Swift.String($0) })
                var measured: Swift.Set<Census.Lint.Tool> = []
                for tool in Census.Lint.Tool.allCases {
                    let findings = Self.cardinal(result["findings"][tool.rawValue])
                    let counted =
                        named == nil
                        ? Swift.Bool(result["measured"]) == true && findings != nil
                        : findings != nil && !unmeasured.contains(tool.rawValue)
                    if counted { measured.insert(tool) }
                    lint.append(
                        .init(
                            repository: repository,
                            head: head,
                            tool: tool,
                            measured: counted,
                            findings: findings ?? 0,
                            notes: Self.cardinal(result["notes"][tool.rawValue]) ?? 0,
                            run: run,
                            at: at
                        )
                    )
                }
                for count in result["rules"].array ?? [] {
                    guard
                        let tool = Census.Lint.Tool(rawValue: Swift.String(count["tool"])),
                        measured.contains(tool),
                        let severity = Census.Lint.Severity(rawValue: Swift.String(count["severity"])),
                        let findings = Self.cardinal(count["findings"]),
                        findings > 0
                    else { continue }
                    let rule = Swift.String(count["rule"])
                    rules.append(
                        .init(
                            repository: repository,
                            head: head,
                            tool: tool,
                            rule: rule.isEmpty ? "unknown" : rule,
                            severity: severity,
                            findings: findings,
                            run: run,
                            at: at
                        )
                    )
                }
            }
            var gates: [Census.Check] = []
            var counts: [Census.Allocation.Count] = []
            var uncounted: [Census.Allocation.Uncounted] = []
            var hops: [Census.Hop.Count] = []
            var hidden: [Census.Hidden.Count] = []
            var entries: [Census.Hidden.Entry] = []
            let keys: [(Census.Check.Kind, Swift.String)] = [
                (.allocations, "allocations"), (.validate, "validate"), (.hops, "hops"), (.hidden, "hidden"), (.readme, "readme"),
                (.interface, "interface"), (.coverage, "coverage"), (.conformances, "conformances"), (.settings, "settings"),
            ]
            for (gate, key) in keys {
                for result in record[key].array ?? [] {
                    guard
                        let repository = repository(result),
                        let head = Git.Object.ID(rawValue: Swift.String(result["sha"])),
                        let state = Census.Check.State(rawValue: Swift.String(result["state"]))
                    else { continue }
                    gates.append(
                        .init(repository: repository, head: head, kind: gate, state: state, detail: Swift.String(result["detail"]), run: run, at: at)
                    )
                    if gate == .hops, state == .green,
                        let functions = Self.cardinal(result["functions"]),
                        let switches = Self.cardinal(result["switches"]),
                        let spawns = Self.cardinal(result["spawns"]),
                        let unknown = Self.cardinal(result["unknown"]),
                        let neither = Self.cardinal(result["neither"])
                    {
                        hops.append(
                            .init(
                                repository: repository,
                                head: head,
                                functions: functions,
                                switches: switches,
                                spawns: spawns,
                                unknown: unknown,
                                neither: neither,
                                run: run,
                                at: at
                            )
                        )
                    }
                    if gate == .hidden, state == .green, let count = Self.hidden(result, repository: repository, head: head, run: run, at: at) {
                        hidden.append(count)
                        for entry in result["entries"].array ?? [] where !Swift.String(entry["function"]).isEmpty {
                            entries.append(
                                .init(
                                    repository: repository,
                                    head: head,
                                    function: Swift.String(entry["function"]),
                                    sources: (entry["sources"].array ?? []).map { Swift.String($0) },
                                    lines: (entry["lines"].array ?? []).map { Swift.String($0) },
                                    run: run,
                                    at: at
                                )
                            )
                        }
                    }
                    guard gate == .allocations else { continue }
                    for line in result["lines"].array ?? [] {
                        let target = Swift.String(line["target"])
                        let call = Swift.String(line["call"])
                        let declaration = Swift.String(line["declaration"])
                        if !call.isEmpty, let count = Self.cardinal(line["count"]), let expected = Self.cardinal(line["expected"]) {
                            let verdict = Swift.String(line["verdict"])
                            let word = verdict.isEmpty ? Swift.String(line["state"]) : verdict
                            counts.append(
                                .init(
                                    repository: repository,
                                    head: head,
                                    target: target,
                                    call: call,
                                    count: count,
                                    expected: expected,
                                    held: word.isEmpty ? (expected == 0 ? count == 0 : count <= expected) : word == "held",
                                    run: run,
                                    at: at
                                )
                            )
                        } else if !declaration.isEmpty {
                            let reason = Swift.String(line["reason"])
                            uncounted.append(
                                .init(
                                    repository: repository,
                                    head: head,
                                    target: target,
                                    declaration: declaration,
                                    reason: reason.isEmpty ? "unknown" : reason,
                                    run: run,
                                    at: at
                                )
                            )
                        }
                    }
                }
            }
            self.init(
                kind: kind,
                run: run,
                started: Self.instant(record["started"]),
                at: at,
                partial: Swift.Bool(record["partial"]) == true,
                rule: Swift.String(record["rule"]),
                swift: Swift.String(record["swift"]),
                image: Swift.String(record["image"]),
                jobs: Self.jobs(record),
                results: results,
                lint: lint,
                rules: rules,
                gates: gates,
                counts: counts,
                uncounted: uncounted,
                hops: hops,
                hidden: hidden,
                entries: entries
            )
        }

        static func hidden(
            _ result: JSON,
            repository: Census.Repository.ID,
            head: Git.Object.ID,
            run: Swift.String,
            at: Time.Instant
        ) -> Census.Hidden.Count? {
            let named = Census.Hidden.Sources.names.compactMap { Self.cardinal(result[$0]) }
            guard
                let functions = Self.cardinal(result["functions"]),
                let count = Self.cardinal(result["hidden"]),
                let unknown = Self.cardinal(result["unknown"]),
                let clean = Self.cardinal(result["clean"]),
                named.count == Census.Hidden.Sources.names.count
            else { return nil }
            return .init(
                repository: repository,
                head: head,
                functions: functions,
                hidden: count,
                unknown: unknown,
                clean: clean,
                sources: .init(
                    taskLocal: named[0],
                    global: named[1],
                    clock: named[2],
                    random: named[3],
                    environment: named[4],
                    files: named[5],
                    network: named[6],
                    processes: named[7]
                ),
                run: run,
                at: at
            )
        }

        static func jobs(_ record: JSON) -> [Census.Sweep.Job] {
            let parts = record["parts"].array ?? []
            var named: Swift.Set<Swift.String> = []
            func job(name: Swift.String, part: Swift.String?, from job: JSON?) -> Census.Sweep.Job {
                let row = part.flatMap { id in parts.first { Swift.String($0["id"]) == id } }
                return .init(
                    name: name,
                    part: part,
                    tested: row.flatMap { cardinal($0["tested"]) },
                    members: row.flatMap { cardinal($0["members"]) },
                    files: row.flatMap { cardinal($0["files"]) },
                    build: row.flatMap { cardinal($0["build_seconds"]) },
                    test: row.flatMap { cardinal($0["test_seconds"]) },
                    rounds: row.flatMap { cardinal($0["rounds"]) },
                    seconds: row.flatMap { cardinal($0["seconds"]) },
                    queued: instant((job ?? row)?["queued"]),
                    started: instant((job ?? row)?["started"]),
                    completed: instant((job ?? row)?["completed"]),
                    conclusion: (job ?? row).map { Swift.String($0["conclusion"]) } ?? ""
                )
            }
            var jobs: [Census.Sweep.Job] = []
            for each in record["jobs"].array ?? [] {
                let name = Swift.String(each["name"])
                guard !name.isEmpty else { continue }
                let part = Swift.String(each["part"])
                let isPart = !part.isEmpty && parts.contains { Swift.String($0["id"]) == part }
                if isPart { named.insert(part) }
                jobs.append(job(name: name, part: isPart ? part : nil, from: each))
            }
            for row in parts {
                let id = Swift.String(row["id"])
                guard !id.isEmpty, !named.contains(id) else { continue }
                jobs.append(job(name: id, part: id, from: nil))
            }
            return jobs
        }

        static func repository(_ name: Swift.String, owner: Swift.String, organization: GitHub.Owner.Login) -> Census.Repository.ID? {
            guard !name.isEmpty else { return nil }
            if name.contains("/") { return .init(name) }
            return .init("\(owner.isEmpty ? organization.underlying : owner)/\(name)")
        }

        static func cardinal(_ json: JSON) -> Cardinal? {
            guard !json.isNull, let number = Swift.Int(json), let count = Swift.UInt(exactly: number) else { return nil }
            return Cardinal(count)
        }

        static func instant(_ json: JSON?) -> Time.Instant? {
            guard let json, !json.isNull else { return nil }
            let text = Swift.String(json)
            guard !text.isEmpty else { return nil }
            do throws(IETF.RFC.`3339`.DateTime.Error) {
                return Time.Instant(try IETF.RFC.`3339`.DateTime(text))
            } catch {
                return nil
            }
        }
    }
#endif
