#if Inventory
    public import Byte
    import Cardinal
    public import Census
    import Git
    public import GitHub
    import IETF_RFC_3339
    import JSON
    import Tagged
    import Time

    extension Census.Sweep {
        public init(
            parsing bytes: [Swift.UInt8],
            organization: GitHub.Owner.Login,
            renamed: [Swift.String: Census.Repository.ID] = [:]
        ) throws(Census.Inventory.Error) {
            self = try bytes.span.bytes { (span: borrowing Swift.Span<Byte>) throws(Census.Inventory.Error) -> Self in
                try Self(reading: span, organization: organization, renamed: renamed)
            }
        }

        init(reading span: borrowing Swift.Span<Byte>, organization: GitHub.Owner.Login, renamed: [Swift.String: Census.Repository.ID] = [:]) throws(Census.Inventory.Error) {
            let header = try Self.header(reading: span)
            var results: [Census.Result] = []
            var lint: [Census.Lint] = []
            var rules: [Census.Lint.Count] = []
            var gated: [Census.Check.Kind: [Census.Check]] = [:]
            var counts: [Census.Allocation.Count] = []
            var uncounted: [Census.Allocation.Uncounted] = []
            var hops: [Census.Hop.Count] = []
            var hidden: [Census.Hidden.Count] = []
            var entries: [Census.Hidden.Entry] = []
            var loosenings: [Census.Loosening] = []
            do throws(Census.Sweep.Failure<Never>) {
                try Self.parts(reading: span, header: header, organization: organization, renamed: renamed) { (part: Part) throws(Never) in
                    switch part {
                    case .result(let result): results.append(result)

                    case .lint(_, let counted, let ruled):
                        lint += counted
                        rules += ruled

                    case .check(let check): gated[check.kind, default: []].append(check)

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
            } catch {
                switch error {
                case .document(let failure): throw failure
                }
            }
            self.init(
                kind: header.kind,
                run: header.run,
                started: header.started,
                at: header.at,
                partial: header.partial,
                rule: header.rule,
                swift: header.swift,
                image: header.image,
                jobs: header.jobs,
                results: results,
                lint: lint,
                rules: rules,
                gates: Self.order.flatMap { gated[$0] ?? [] },
                counts: counts,
                uncounted: uncounted,
                hops: hops,
                hidden: hidden,
                entries: entries,
                loosenings: loosenings
            )
        }

        static let described: Swift.Set<Swift.String> = ["platform", "run", "started", "finished", "partial", "rule", "swift", "image", "jobs", "parts"]

        public static func header(reading span: borrowing Swift.Span<Byte>) throws(Census.Inventory.Error) -> Header {
            let record: JSON
            do throws(JSON.Error) {
                var events = JSON.Span.Stream(span)
                guard events.peek() == UInt8(ascii: "{") else { throw .typeMismatch(expected: "object", got: "\(events.peek().map { Character(Unicode.Scalar($0)) } ?? " ")") }
                try events.expect(.objectStart)
                var members: [(Swift.String, JSON)] = []
                while let key = try Self.key(&events) {
                    if Self.described.contains(key) { members.append((key, try JSON(events: &events))) } else { try events.skip() }
                }
                record = .object(members)
            } catch {
                guard case .typeMismatch = error else { throw .sweep("\(error)") }
                throw .sweep("not an object")
            }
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
            return Header(
                kind: kind,
                run: run,
                started: Self.instant(record["started"]),
                at: at,
                partial: Swift.Bool(record["partial"]) == true,
                rule: Swift.String(record["rule"]),
                swift: Swift.String(record["swift"]),
                image: Swift.String(record["image"]),
                jobs: Self.jobs(record)
            )
        }

        public static func parts<Written: Swift.Error>(
            reading span: borrowing Swift.Span<Byte>,
            header: Header,
            organization: GitHub.Owner.Login,
            renamed: [Swift.String: Census.Repository.ID] = [:],
            _ each: (Part) throws(Written) -> Void
        ) throws(Census.Sweep.Failure<Written>) {
            let kind = header.kind
            let run = header.run
            let at = header.at
            var failure: Written?
            func emit(_ part: Part) {
                guard failure == nil else { return }
                do throws(Written) { try each(part) } catch { failure = error }
            }
            func repository(_ result: JSON) -> Census.Repository.ID? {
                guard let named = Self.repository(Swift.String(result["name"]), owner: Swift.String(result["owner"])) else { return nil }
                return renamed[named.underlying.lowercased()] ?? named
            }
            func result(_ result: JSON) {
                guard
                    let repository = repository(result),
                    let head = Git.Object.ID(rawValue: Swift.String(result["sha"])),
                    let state = Census.Check.State(rawValue: Swift.String(result["state"]))
                else { return }
                emit(
                    .result(
                        .init(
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
                    )
                )
            }
            func linted(_ result: JSON) {
                guard
                    let repository = repository(result),
                    let head = Git.Object.ID(rawValue: Swift.String(result["sha"]))
                else { return }
                let named = result["unmeasured_tools"].array
                let unmeasured = Swift.Set((named ?? []).map { Swift.String($0) })
                var measured: Swift.Set<Census.Lint.Tool> = []
                var lint: [Census.Lint] = []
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
                var rules: [Census.Lint.Count] = []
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
                emit(.lint(repository, lint, rules))
            }
            func gate(_ gate: Census.Check.Kind, _ result: JSON) {
                guard
                    let repository = repository(result),
                    let head = Git.Object.ID(rawValue: Swift.String(result["sha"])),
                    let state = Census.Check.State(rawValue: Swift.String(result["state"]))
                else { return }
                emit(.check(.init(repository: repository, head: head, kind: gate, state: state, detail: Swift.String(result["detail"]), run: run, at: at)))
                switch gate {
                case .hops:
                    var hops: [Census.Hop.Count] = []
                    if state == .green,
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
                    emit(.hops(repository, hops))

                case .hidden:
                    var hidden: [Census.Hidden.Count] = []
                    var entries: [Census.Hidden.Entry] = []
                    if state == .green, let count = Self.hidden(result, repository: repository, head: head, run: run, at: at) {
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
                    emit(.hidden(repository, hidden, entries))

                case .allocations:
                    var counts: [Census.Allocation.Count] = []
                    var uncounted: [Census.Allocation.Uncounted] = []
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
                    emit(.allocations(repository, counts, uncounted))

                default:
                    break
                }
            }
            func loosened(_ finding: JSON) {
                guard
                    let repository = repository(finding),
                    let commit = Git.Object.ID(rawValue: Swift.String(finding["commit"])),
                    let line = Self.cardinal(finding["line"])
                else { return }
                let file = Swift.String(finding["file"])
                let kind = Swift.String(finding["kind"])
                guard !file.isEmpty, !kind.isEmpty else { return }
                emit(
                    .loosenings(
                        repository,
                        [
                            .init(
                                repository: repository,
                                commit: commit,
                                file: file,
                                line: line,
                                kind: kind,
                                test: Swift.String(finding["test"]),
                                named: Swift.Bool(finding["named"]) == true,
                                run: run,
                                at: at
                            )
                        ]
                    )
                )
            }

            do throws(JSON.Error) {
                var events = JSON.Span.Stream(span)
                try events.expect(.objectStart)
                while failure == nil, let key = try Self.key(&events) {
                    var state = Walk.start
                    if key == "results" {
                        while failure == nil, let element = try Self.element(&events, &state) { result(element) }
                    } else if key == "expectations" {
                        while failure == nil, let element = try Self.element(&events, &state) { loosened(element) }
                    } else if key == "lint", events.peek() == UInt8(ascii: "{") {
                        try events.expect(.objectStart)
                        while failure == nil, let member = try Self.key(&events) {
                            guard member == "results" else {
                                try events.skip()
                                continue
                            }
                            var inner = Walk.start
                            while failure == nil, let element = try Self.element(&events, &inner) { linted(element) }
                        }
                    } else if let gated = Self.gates[key] {
                        while failure == nil, let element = try Self.element(&events, &state) { gate(gated, element) }
                    } else {
                        try events.skip()
                    }
                }
            } catch {
                throw .document(.sweep("\(error)"))
            }
            if let failure { throw .part(failure) }
        }

        static let gates: [Swift.String: Census.Check.Kind] = [
            "allocations": .allocations, "validate": .validate, "hops": .hops, "hidden": .hidden, "readme": .readme,
            "interface": .interface, "coverage": .coverage, "conformances": .conformances, "settings": .settings,
        ]

        static let order: [Census.Check.Kind] = [.allocations, .validate, .hops, .hidden, .readme, .interface, .coverage, .conformances, .settings]

        @_lifetime(events: copy events)
        static func key(_ events: inout JSON.Span.Stream) throws(JSON.Error) -> Swift.String? {
            while let token = try events.next() {
                switch token {
                case .objectEnd: return nil
                case .comma: continue

                case .string:
                    let key = try events.string()
                    try events.expect(.colon)
                    return key

                default: throw .invalidSyntax(message: "expected a key, got \(token.description)", location: events.position().location)
                }
            }
            return nil
        }

        @_lifetime(events: copy events)
        static func element(_ events: inout JSON.Span.Stream, _ walk: inout Walk) throws(JSON.Error) -> JSON? {
            switch walk {
            case .done:
                return nil

            case .start:
                guard events.peek() == UInt8(ascii: "[") else {
                    try events.skip()
                    walk = .done
                    return nil
                }
                try events.expect(.arrayStart)
                if events.peek() == UInt8(ascii: "]") {
                    _ = try events.next()
                    walk = .done
                    return nil
                }
                walk = .inside
                return try JSON(events: &events)

            case .inside:
                guard let token = try events.next(), token != .arrayEnd else {
                    walk = .done
                    return nil
                }
                guard token == .comma else {
                    throw .invalidSyntax(message: "expected ',' or ']', got \(token.description)", location: events.position().location)
                }
                return try JSON(events: &events)
            }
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

        static func repository(_ name: Swift.String, owner: Swift.String) -> Census.Repository.ID? {
            guard !name.isEmpty else { return nil }
            if name.contains("/") { return .init(name) }
            guard !owner.isEmpty else { return nil }
            return .init("\(owner)/\(name)")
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
