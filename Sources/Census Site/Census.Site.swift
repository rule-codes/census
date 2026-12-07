#if Site
    public import Byte
    public import Census
    public import Census_API
    import Census_HTML
    import Census_Inventory
    import HTML
    import JSON
    import Operation
    public import IETF_RFC_9110
    import Tagged

    extension Census {
        /// The census's pages over HTTP: a request becomes the call it asks, the call is answered by ``Census/Pages``, and
        /// the answer is drawn as a page or written as its JSON copy. Both forms come from the one answer.
        public struct Site: Swift.Sendable {
            public let pages: Census.Pages

            public init(pages: Census.Pages) {
                self.pages = pages
            }
        }
    }

    extension Census.Site {
        public typealias Answer = IETF.RFC.`9110`.Message.Response<[Byte]>

        /// The answer to `request`; nil when it asks none of the census's pages.
        public func answer<Content>(_ request: IETF.RFC.`9110`.Message.Request<Content>) async -> Answer? {
            guard let asked = Census.Pages.Asked(request) else { return nil }
            return await Self.answer(asked, from: pages)
        }

        /// What `asked` answers, read from `pages`.
        public static func answer(_ asked: Census.Pages.Asked, from pages: Census.Pages) async -> Answer {
            let json = asked.form == .json
            let eliminate = Census.Pages.Call.Eliminator<Answer>(
                worklist: { application in
                    let worklist = try await application.run(on: pages)
                    guard let repository = application.input.repository else {
                        if json { return Self.copy(JSON(worklist)) }
                        return Self.page(
                            title: "Work list",
                            copy: Census.Pages.address(worklist: nil, run: application.input.run, form: .json),
                            content: Census.HTML.Worklist(worklist)
                        )
                    }
                    let checks = try await pages.checks(repository: repository, kind: nil, state: nil)
                    let lint = try await pages.lint(repository: repository, tool: nil)
                    if json { return Self.copy(JSON(worklist, checks: checks, lint: lint)) }
                    return Self.page(
                        title: "Work list of \(repository.underlying)",
                        copy: Census.Pages.address(worklist: repository, run: application.input.run, form: .json),
                        content: Census.HTML.Repository(worklist, checks: checks, lint: lint)
                    )
                },
                findings: { application in
                    let findings = try await application.run(on: pages)
                    if json { return Self.copy(JSON(findings: findings)) }
                    return Self.page(
                        title: application.input.rule.map { "Findings of \($0)" } ?? "Findings",
                        copy: Census.Pages.address(findings: application.input.rule, run: application.input.run, form: .json),
                        content: Census.HTML.Findings(findings)
                    )
                },
                runs: { application in
                    let runs = try await application.run(on: pages)
                    if json { return Self.copy(JSON(runs: runs)) }
                    return Self.page(title: "Runs", copy: Census.Pages.address(runs: .json), content: Census.HTML.Runs(runs))
                },
                checks: { application in
                    let checks = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(checks: checks)) }
                    return Self.page(
                        title: input.repository.map { "Checks of \($0.underlying)" } ?? "Checks",
                        copy: Census.Pages.address(checks: input.repository, kind: input.kind, state: input.state, form: .json),
                        content: Census.HTML.Checks(checks)
                    )
                },
                lint: { application in
                    let lint = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(lint: lint)) }
                    return Self.page(
                        title: input.repository.map { "Lint of \($0.underlying)" } ?? "Lint",
                        copy: Census.Pages.address(lint: input.repository, tool: input.tool, form: .json),
                        content: Census.HTML.Lint(lint)
                    )
                },
                rules: { application in
                    let rules = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(rules: rules)) }
                    return Self.page(
                        title: input.rule.map { "Lint rule \($0)" } ?? input.repository.map { "Lint rules of \($0.underlying)" } ?? "Lint rules",
                        copy: Census.Pages.address(rules: input.repository, tool: input.tool, rule: input.rule, form: .json),
                        content: Census.HTML.Rules(rules)
                    )
                },
                sweeps: { application in
                    let sweeps = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(sweeps: sweeps)) }
                    return Self.page(
                        title: input.sweep.map { "Sweep \($0.underlying)" } ?? "Sweeps",
                        copy: Census.Pages.address(sweeps: input.kind, sweep: input.sweep, form: .json),
                        content: Census.HTML.Sweeps(sweeps)
                    )
                },
                harness: { application in
                    let harness = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(harness: harness)) }
                    return Self.page(
                        title: input.repository.map { "Harness of \($0.underlying)" } ?? "Harness",
                        copy: Census.Pages.address(harness: input.repository, tool: input.tool, form: .json),
                        content: Census.HTML.Harness(harness)
                    )
                },
                traits: { application in
                    let traits = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(traits: traits)) }
                    return Self.page(
                        title: "Traits of \(input.repository.underlying)",
                        copy: Census.Pages.address(traits: input.repository, run: input.run, form: .json),
                        content: Census.HTML.Traits(traits)
                    )
                },
                counts: { application in
                    let allocations = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(allocations: allocations)) }
                    return Self.page(
                        title: input.repository.map { "Allocation counts of \($0.underlying)" } ?? "Allocation counts",
                        copy: Census.Pages.address(counts: input.repository, form: .json),
                        content: Census.HTML.Counts(allocations)
                    )
                },
                ready: { application in
                    let ready = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(ready: ready)) }
                    return Self.page(
                        title: input.repository.map { "Readiness of \($0.underlying)" } ?? "Readiness",
                        copy: Census.Pages.address(ready: input.repository, form: .json),
                        content: Census.HTML.Ready(ready)
                    )
                },
                results: { application in
                    let results = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(results: results)) }
                    return Self.page(
                        title: "Results of \(input.repository.underlying)",
                        copy: Census.Pages.address(results: input.repository, kind: input.kind, form: .json),
                        content: Census.HTML.Results(results)
                    )
                },
                days: { application in
                    let days = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(days: days)) }
                    return Self.page(
                        title: "Days of \(input.repository.underlying)",
                        copy: Census.Pages.address(days: input.repository, kind: input.kind, form: .json),
                        content: Census.HTML.Days(days)
                    )
                }
            )
            do {
                return try await eliminate(asked.call)
            } catch Census.Absence.notFound {
                return Self.refusal(.notFound, "not held by the census", json: json)
            } catch {
                return Self.refusal(.serviceUnavailable, "the census could not be read just now; try again", json: json)
            }
        }
    }

    extension Census.Site {
        /// Every answer may be kept for a minute: the census changes with a run, at most every few minutes.
        static let caching = "public, max-age=60"

        static func copy(_ json: JSON) -> Answer {
            answer(.ok, type: "application/json", bytes: [Byte](utf8: json.serialize()))
        }

        static func page(title: Swift.String, copy: Swift.String, content: some HTML.View & Sendable) -> Answer {
            let document = Census.HTML.Document(title: title, copy: copy, content: content)
            return answer(.ok, type: "text/html; charset=utf-8", bytes: Swift.Array(ContiguousArray<Byte>(document, configuration: nil)))
        }

        static func refusal(_ status: IETF.RFC.`9110`.Status, _ reason: Swift.String, json: Swift.Bool) -> Answer {
            if json { return answer(status, type: "application/json", bytes: [Byte](utf8: JSON.object([("error", .string(reason))]).serialize())) }
            return answer(status, type: "text/plain; charset=utf-8", bytes: [Byte](utf8: reason))
        }

        static func answer(_ status: IETF.RFC.`9110`.Status, type: Swift.String, bytes: [Byte]) -> Answer {
            var headers: IETF.RFC.`9110`.Message.Headers = [
                IETF.RFC.`9110`.Field(name: .contentType, value: IETF.RFC.`9110`.Field.Value(unchecked: type))
            ]
            if status == .ok {
                headers.append(IETF.RFC.`9110`.Field(name: .cacheControl, value: IETF.RFC.`9110`.Field.Value(unchecked: caching)))
            }
            return Answer(status: status, headers: headers, content: bytes)
        }
    }
#endif
