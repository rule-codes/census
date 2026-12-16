#if HTML
    import Cardinal
    public import Census
    import Census_Routing
    public import HTML
    import HTML_CSS
    import Tagged

    extension Census.HTML {
        // UNFROZEN: A page's parts; they change with the page.
        public struct Entry: Sendable {
            let entry: Census.Catalogue.Entry
            let licence: Census.Catalogue.Licence?
            let placement: Census.Placement?
            let rawChecks: [Census.Check]
            let checks: Table
            let lint: Lint

            public init(
                _ entry: Census.Catalogue.Entry,
                licence: Census.Catalogue.Licence? = nil,
                checks: [Census.Check],
                lint: [Census.Lint],
                placement: Census.Placement? = nil
            ) {
                self.entry = entry
                self.licence = licence
                self.placement = placement
                self.rawChecks = checks
                self.checks = Table(
                    heads: ["Check", "State", "Since", "Detail"],
                    rows: checks.map { check in
                        Row(cells: [check.kind.description, check.state.description, Census.HTML.moment(check.since), check.detail], link: nil)
                    }
                )
                self.lint = Lint(lint)
            }
        }
    }

    extension Census.HTML.Entry {
        var summary: Swift.String { .init(summary: self) }

        var facts: [Swift.String] { .init(facts: self) }

        var source: Swift.String { .init(source: self) }

        var dependency: Swift.String { .init(dependency: self) }

        static func links(_ repositories: [Census.Repository.ID]) -> [Census.HTML.Link] {
            repositories.map { repository in
                Census.HTML.Link(
                    address: Census.Pages.address(entry: repository),
                    label: repository.underlying.split(separator: "/").last.map(Swift.String.init)
                        ?? repository.underlying
                )
            }
        }
    }

    extension Swift.String {
        init(summary page: Census.HTML.Entry) {
            self = "A Swift package of class \(page.entry.class), at depth \(Swift.Int(clamping: page.entry.depth))."
        }

        init(source page: Census.HTML.Entry) {
            self = "https://github.com/" + page.entry.repository.underlying
        }

        init(dependency page: Census.HTML.Entry) {
            let identity = page.entry.name
            self =
                ([#".package(url: "\#(page.source)", branch: "main")"#]
                + page.entry.products.map { #".product(name: "\#($0)", package: "\#(identity)")"# })
                .joined(separator: "\n")
        }
    }

    extension [Swift.String] {
        init(facts page: Census.HTML.Entry) {
            var parts: [Swift.String] = []
            if !page.rawChecks.isEmpty {
                let green = page.rawChecks.count { $0.state == .green }
                let red = page.rawChecks.count { $0.state == .red }
                var states: [Swift.String] = []
                if green > 0 { states.append("\(green) green") }
                if red > 0 { states.append("\(red) red") }
                for state in [Census.Check.State.excepted, .empty, .offplatform] {
                    let count = page.rawChecks.count { $0.state == state }
                    if count > 0 { states.append("\(count) \(state)") }
                }
                if !states.isEmpty { parts.append("Checks: " + states.joined(separator: ", ")) }
            }
            if let statement = page.placement?.statement {
                if !statement.platforms.isEmpty {
                    parts.append("Platforms: " + statement.platforms.joined(separator: ", "))
                }
                if let embedded = statement.embeddedTarget, !embedded.isEmpty {
                    parts.append("Embedded: " + embedded)
                }
                if let organization = statement.organization, !organization.isEmpty {
                    parts.append("Organization: " + organization)
                }
                if let layer = statement.layer {
                    parts.append("Platform package, layer " + layer.rawValue)
                }
                if let proof = statement.proof {
                    parts.append("Upstream tests: \(Swift.Int(clamping: proof.passing)) of \(Swift.Int(clamping: proof.tests)) pass")
                }
            }
            self = parts
        }
    }

    extension Census.HTML.Entry: HTML.View {
        public var body: some HTML.View {
            if let description = entry.description {
                HTML.p { description }.class(HTML.Site.Class.lead)
                HTML.p { summary }
            } else {
                HTML.p { summary }.class(HTML.Site.Class.lead)
            }
            if !facts.isEmpty {
                HTML.p { facts.joined(separator: " · ") }.class(HTML.Site.Class.soft)
            }
            HTML.p {
                HTML.a(href: .init(value: source)) { "Source on GitHub" }
                " · "
                HTML.a(href: .init(value: source + "#readme")) { "README" }
                " · "
                HTML.a(href: .init(value: Census.Pages.address(interface: entry.repository))) { "Interface" }
                " · "
                HTML.a(href: .init(value: Census.Pages.address(coverage: entry.repository))) { "Coverage" }
                " · "
                HTML.a(href: .init(value: Census.Pages.address(conformances: entry.repository))) { "Conformances" }
                " · "
                HTML.a(href: .init(value: Census.Pages.address(unused: entry.repository))) { "Unused names" }
                " · "
                HTML.a(href: .init(value: Census.Pages.address(worklist: entry.repository))) { "Work list" }
            }
            HTML.h2 { "Use it" }
            HTML.Site.Code(dependency, copy: "Copy")
            if let licence {
                HTML.h2 { "Licence" }
                HTML.p {
                    licence.text
                    " "
                    HTML.a(href: .init(value: licence.address)) { licence.label }
                    "."
                }
            }
            HTML.h2 { "Products" }
            if entry.products.isEmpty {
                HTML.p { "It vends no library product." }
            } else {
                HTML.ul { entry.products.map { product in HTML.li { product } } }
            }
            HTML.h2 { "Depends on" }
            if entry.takes.isEmpty {
                HTML.p { "No other package of the catalogue." }
            } else {
                HTML.ul {
                    Self.links(entry.takes).map { link in
                        HTML.li { HTML.a(href: .init(value: link.address)) { link.label } }
                    }
                }
            }
            HTML.h2 { "Used by" }
            if entry.taken.isEmpty {
                HTML.p { "No other package of the catalogue." }
            } else {
                HTML.ul {
                    Self.links(entry.taken).map { link in
                        HTML.li { HTML.a(href: .init(value: link.address)) { link.label } }
                    }
                }
            }
            HTML.h2 { "Checks" }
            checks
            HTML.h2 { "Lint" }
            lint
        }
    }
#endif
