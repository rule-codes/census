#if HTML
    public import Census
    import Census_API
    public import HTML
    import HTML_CSS
    import Tagged

    extension Census.HTML {
        /// One library of the catalogue: its layer, where its source is, how a manifest takes it, its products, what it
        /// depends on and what depends on it, and its latest checks and lint counts.
        public struct Entry: Sendable {
            let entry: Census.Catalogue.Entry
            let licence: Census.Catalogue.Licence?
            let checks: Table
            let lint: Lint

            public init(_ entry: Census.Catalogue.Entry, licence: Census.Catalogue.Licence? = nil, checks: [Census.Check], lint: [Census.Lint]) {
                self.entry = entry
                self.licence = licence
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
        /// Where the library's source is.
        var source: Swift.String { "https://github.com/" + entry.repository.underlying }

        /// The line a manifest takes the library with.
        var dependency: Swift.String { #".package(url: "\#(source)", branch: "main")"# }

        /// `repositories` as links to their entries, by name.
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

    extension Census.HTML.Entry: HTML.View {
        public var body: some HTML.View {
            if let description = entry.description {
                HTML.p { description }.class(HTML.Site.Class.lead)
                HTML.p { "A Swift package of the \(Census.HTML.Catalogue.title(of: entry.layer).lowercased()) layer." }
            } else {
                HTML.p {
                    "A Swift package of the \(Census.HTML.Catalogue.title(of: entry.layer).lowercased()) layer."
                }.class(HTML.Site.Class.lead)
            }
            HTML.p {
                HTML.a(href: .init(value: source)) { "Source on GitHub" }
                " · "
                HTML.a(href: .init(value: source + "#readme")) { "README" }
                " · "
                HTML.a(href: .init(value: Census.Pages.address(worklist: entry.repository))) { "Work list" }
            }
            HTML.h2 { "Use it" }
            HTML.Site.Code(dependency)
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
