#if Site
    public import Byte
    public import Census
    public import Census_API
    public import Census_HTML
    import Census_Inventory
    import HTML
    public import HTML_CSS
    public import HTML_Site
    import JSON
    import Operation
    public import IETF_RFC_9110
    import Tagged

    extension Census {
        // UNFROZEN: The site's settings; gains a field for each new setting.
        public struct Site: Swift.Sendable {
            public let pages: Census.Pages
            public let setting: WHATWG.HTML.Site.Setting
            public let licence: Census.Catalogue.Licence?

            public init(pages: Census.Pages, setting: WHATWG.HTML.Site.Setting = Census.HTML.setting, licence: Census.Catalogue.Licence? = nil) {
                self.pages = pages
                self.setting = setting
                self.licence = licence
            }
        }
    }

    extension Census.Site {
        public typealias Answer = IETF.RFC.`9110`.Message.Response<[Byte]>

        public func answer<Content>(_ request: IETF.RFC.`9110`.Message.Request<Content>, in setting: HTML.Site.Setting? = nil) async -> Answer? {
            await Self.answer(self, request, in: setting)
        }

        static func answer<Content>(
            _ site: Self,
            _ request: IETF.RFC.`9110`.Message.Request<Content>,
            in setting: HTML.Site.Setting?
        ) async -> Answer? {
            guard let asked = Census.Pages.Asked(request) else { return nil }
            return await Self.answer(asked, from: site.pages, in: setting ?? site.setting, licence: site.licence)
        }

        public static func answer(
            _ asked: Census.Pages.Asked,
            from pages: Census.Pages,
            in setting: HTML.Site.Setting = Census.HTML.setting,
            licence: Census.Catalogue.Licence? = nil
        ) async -> Answer {
            let json = asked.form == .json
            let eliminate = Census.Pages.Call.Eliminator<Answer>(
                worklist: { application in
                    let worklist = try await application.run(on: pages)
                    guard let repository = application.input.repository else {
                        if json { return Self.copy(JSON(worklist)) }
                        return Self.page(
                            in: setting,
                            title: "Work list",
                            copy: Census.Pages.address(worklist: nil, run: application.input.run, form: .json),
                            content: Census.HTML.Worklist(worklist)
                        )
                    }
                    let checks = try await pages.checks(repository: repository, kind: nil, state: nil)
                    let lint = try await pages.lint(repository: repository, tool: nil)
                    let placement = try await Census.Pages.placed(repository, in: pages)
                    if json { return Self.copy(JSON(worklist, checks: checks, lint: lint, placement: placement)) }
                    return Self.page(
                        in: setting,
                        title: "Work list of \(repository.underlying)",
                        copy: Census.Pages.address(worklist: repository, run: application.input.run, form: .json),
                        content: Census.HTML.Repository(worklist, checks: checks, lint: lint, placement: placement)
                    )
                },
                findings: { application in
                    let findings = try await application.run(on: pages)
                    if json { return Self.copy(JSON(findings: findings)) }
                    return Self.page(
                        in: setting,
                        title: application.input.rule.map { "Findings of \($0)" } ?? "Findings",
                        copy: Census.Pages.address(findings: application.input.rule, run: application.input.run, form: .json),
                        content: Census.HTML.Findings(findings)
                    )
                },
                runs: { application in
                    let runs = try await application.run(on: pages)
                    if json { return Self.copy(JSON(runs: runs)) }
                    return Self.page(in: setting, title: "Runs", copy: Census.Pages.address(runs: .json), content: Census.HTML.Runs(runs))
                },
                checks: { application in
                    let checks = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(checks: checks)) }
                    return Self.page(
                        in: setting,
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
                        in: setting,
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
                        in: setting,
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
                        in: setting,
                        title: input.sweep.map { "Sweep \($0.underlying)" } ?? "Sweeps",
                        copy: Census.Pages.address(sweeps: input.kind, sweep: input.sweep, form: .json),
                        content: Census.HTML.Sweeps(sweeps)
                    )
                },
                plans: { application in
                    Self.copy(JSON(plans: try await application.run(on: pages)))
                },
                harness: { application in
                    let harness = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(harness: harness)) }
                    return Self.page(
                        in: setting,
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
                        in: setting,
                        title: "Traits of \(input.repository.underlying)",
                        copy: Census.Pages.address(traits: input.repository, run: input.run, form: .json),
                        content: Census.HTML.Traits(traits)
                    )
                },
                burden: { application in
                    let burdens = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(burdens: burdens)) }
                    return Self.page(
                        in: setting,
                        title: input.repository.map { "Burden of \($0.underlying)" } ?? "Burden",
                        copy: Census.Pages.address(burden: input.repository, run: input.run, form: .json),
                        content: Census.HTML.Burden(burdens)
                    )
                },
                counts: { application in
                    let allocations = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(allocations: allocations)) }
                    return Self.page(
                        in: setting,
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
                        in: setting,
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
                        in: setting,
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
                        in: setting,
                        title: "Days of \(input.repository.underlying)",
                        copy: Census.Pages.address(days: input.repository, kind: input.kind, form: .json),
                        content: Census.HTML.Days(days)
                    )
                },
                catalogue: { application in
                    let catalogue = try await application.run(on: pages)
                    let input = application.input
                    let found = try await Self.found(in: pages)
                    let organizations = Census.HTML.Catalogue.organizations(of: found)
                    if let organization = asked.organization {
                        guard organizations.contains(where: { $0.underlying.lowercased() == organization.underlying.lowercased() })
                        else { throw Census.Absence.notFound }
                        let members = Census.HTML.Catalogue.members(of: found, in: organization, name: input.name)
                        if json { return Self.copy(JSON(placement: members)) }
                        let whole = try await pages.catalogue(stated: nil, name: nil)
                        return Self.page(
                            in: setting,
                            title: "Packages",
                            copy: Census.Pages.address(catalogue: nil, name: input.name, organization: organization, form: .json),
                            tabs: false,
                            content: Census.HTML.Catalogue(
                                whole,
                                of: whole,
                                name: input.name,
                                organizations: organizations,
                                organization: organization,
                                members: members
                            )
                        )
                    }
                    let shown = asked.platform.map { catalogue.filtered(platform: $0) } ?? catalogue
                    if json { return Self.copy(JSON(catalogue: shown)) }
                    let whole = input.stated == nil && input.name == nil ? catalogue : try await pages.catalogue(stated: nil, name: nil)
                    return Self.page(
                        in: setting,
                        title: "Packages",
                        copy: Census.Pages.address(
                            catalogue: input.stated,
                            name: input.name,
                            platform: asked.platform,
                            order: asked.order,
                            form: .json
                        ),
                        tabs: false,
                        content: Census.HTML.Catalogue(
                            shown,
                            of: whole,
                            class: input.stated,
                            name: input.name,
                            platform: asked.platform,
                            order: asked.order ?? .name,
                            organizations: organizations
                        )
                    )
                },
                entry: { application in
                    let entry = try await application.run(on: pages)
                    if json { return Self.copy(JSON(entry, licence: licence)) }
                    let checks = try await pages.checks(repository: entry.repository, kind: nil, state: nil)
                    let lint = try await pages.lint(repository: entry.repository, tool: nil)
                    let placement = try await Census.Pages.placed(entry.repository, in: pages)
                    return Self.page(
                        in: setting,
                        title: entry.name,
                        copy: Census.Pages.address(entry: entry.repository, form: .json),
                        tabs: false,
                        content: Census.HTML.Entry(entry, licence: licence, checks: checks, lint: lint, placement: placement)
                    )
                },
                status: { application in
                    let status = try await application.run(on: pages)
                    if json { return Self.copy(JSON(status: status)) }
                    let catalogue = try await pages.catalogue(stated: nil, name: nil)
                    return Self.page(
                        in: setting,
                        title: "Status",
                        copy: Census.Pages.address(status: .json),
                        current: Census.Pages.address(status: .page),
                        content: Census.HTML.Status(status, catalogue: catalogue)
                    )
                },
                placement: { application in
                    let placement = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(placement: placement)) }
                    return Self.page(
                        in: setting,
                        title: input.owner.map { "Placement of \($0.underlying)" } ?? "Placement",
                        copy: Census.Pages.address(placement: input.owner, form: .json),
                        content: Census.HTML.Placement(placement)
                    )
                },
                thinning: { application in
                    let thinning = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(thinning: thinning)) }
                    return Self.page(
                        in: setting,
                        title: input.repository.map { "Thinning of \($0.underlying)" } ?? "Thinning",
                        copy: Census.Pages.address(thinning: input.repository, run: input.run, form: .json),
                        content: Census.HTML.Thinning(thinning)
                    )
                },
                shapes: { application in
                    let shapes = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(shapes: shapes)) }
                    return Self.page(
                        in: setting,
                        title: input.repository.map { "Shapes of \($0.underlying)" } ?? "Shapes",
                        copy: Census.Pages.address(shapes: input.repository, run: input.run, form: .json),
                        content: Census.HTML.Shapes(shapes)
                    )
                },
                locks: { application in
                    let locks = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(locks: locks)) }
                    return Self.page(
                        in: setting,
                        title: input.repository.map { "Locks of \($0.underlying)" } ?? "Locks",
                        copy: Census.Pages.address(locks: input.repository, run: input.run, form: .json),
                        content: Census.HTML.Locks(locks)
                    )
                },
                namesakes: { application in
                    let namesakes = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(namesakes: namesakes)) }
                    return Self.page(
                        in: setting,
                        title: input.atom.map { "Namesakes of \($0.underlying)" } ?? "Namesakes",
                        copy: Census.Pages.address(namesakes: input.atom, run: input.run, form: .json),
                        content: Census.HTML.Namesakes(namesakes)
                    )
                },
                settled: { application in
                    let settled = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(settled: settled)) }
                    return Self.page(
                        in: setting,
                        title: input.repository.map { "Settled types of \($0.underlying)" } ?? "Settled types",
                        copy: Census.Pages.address(settled: input.repository, run: input.run, form: .json),
                        content: Census.HTML.Settled(settled)
                    )
                },
                roles: { application in
                    let roles = try await application.run(on: pages)
                    let input = application.input
                    if json { return Self.copy(JSON(roles: roles)) }
                    return Self.page(
                        in: setting,
                        title: input.role.map { "Roles for \($0)" } ?? "Roles",
                        copy: Census.Pages.address(roles: input.role, run: input.run, form: .json),
                        content: Census.HTML.Roles(roles)
                    )
                },
                symbols: { application in
                    let interface = try await application.run(on: pages)
                    if json { return Self.copy(JSON(interface)) }
                    return Self.page(
                        in: setting,
                        title: "Interface of \(interface.repository.underlying)",
                        copy: Census.Pages.address(interface: interface.repository, form: .json),
                        content: Census.HTML.Interface(interface)
                    )
                },
                coverage: { application in
                    let held = try await application.run(on: pages)
                    if json { return Self.copy(JSON(held)) }
                    return Self.page(
                        in: setting,
                        title: "Coverage of \(held.repository.underlying)",
                        copy: Census.Pages.address(coverage: held.repository, form: .json),
                        content: Census.HTML.Coverage(held)
                    )
                },
                conformances: { application in
                    let held = try await application.run(on: pages)
                    if json { return Self.copy(JSON(held)) }
                    return Self.page(
                        in: setting,
                        title: "Conformances of \(held.repository.underlying)",
                        copy: Census.Pages.address(conformances: held.repository, form: .json),
                        content: Census.HTML.Conformances(held)
                    )
                },
                unused: { application in
                    let held = try await application.run(on: pages)
                    if json { return Self.copy(JSON(held)) }
                    return Self.page(
                        in: setting,
                        title: "Unused public names of \(held.repository.underlying)",
                        copy: Census.Pages.address(unused: held.repository, form: .json),
                        content: Census.HTML.Unused(held)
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
        static let caching = "public, max-age=60, stale-while-revalidate=300"

        static func found(in pages: Census.Pages) async throws(Census.Absence) -> [Census.Placement] {
            do throws(Census.Absence) {
                return try await pages.placement(owner: nil, repository: nil).filter(\.isFound)
            } catch .notFound {
                return []
            }
        }

        static func copy(_ json: JSON) -> Answer {
            answer(.ok, type: "application/json", bytes: [Byte](utf8: json.serialize()))
        }

        static func page(
            in setting: HTML.Site.Setting,
            title: Swift.String,
            copy: Swift.String,
            current: Swift.String = Census.Pages.address(catalogue: nil),
            tabs: Swift.Bool = true,
            content: some HTML.View & Sendable
        ) -> Answer {
            let document = Census.HTML.Document(title: title, copy: copy, setting: setting, current: current, tabs: tabs, content: content)
            let bytes = Swift.Array(ContiguousArray<Byte>(document, configuration: nil))
            guard case .member = setting.frame.sidebar.person else { return answer(.ok, type: "text/html; charset=utf-8", bytes: bytes) }
            return answer(.ok, type: "text/html; charset=utf-8", bytes: bytes, storing: "no-store")
        }

        static func refusal(_ status: IETF.RFC.`9110`.Status, _ reason: Swift.String, json: Swift.Bool) -> Answer {
            if json { return answer(status, type: "application/json", bytes: [Byte](utf8: JSON.object([("error", .string(reason))]).serialize())) }
            return answer(status, type: "text/plain; charset=utf-8", bytes: [Byte](utf8: reason))
        }

        static func answer(_ status: IETF.RFC.`9110`.Status, type: Swift.String, bytes: [Byte], storing: Swift.String = caching) -> Answer {
            var headers: IETF.RFC.`9110`.Message.Headers = [
                IETF.RFC.`9110`.Field(name: .contentType, value: IETF.RFC.`9110`.Field.Value(unchecked: type))
            ]
            if status == .ok {
                headers.append(IETF.RFC.`9110`.Field(name: .cacheControl, value: IETF.RFC.`9110`.Field.Value(unchecked: storing)))
            }
            return Answer(status: status, headers: headers, content: bytes)
        }
    }
#endif
