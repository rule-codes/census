#if HTML
    public import Cardinal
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
            let checks: Checks
            let lint: Lint
            let work: Cardinal

            /// `work` is how many items the work list holds for it.
            public init(
                _ entry: Census.Catalogue.Entry,
                checks: [Census.Check],
                lint: [Census.Lint],
                work: Cardinal
            ) {
                self.entry = entry
                self.checks = Checks(checks)
                self.lint = Lint(lint)
                self.work = work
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
            HTML.p {
                "A Swift package of the \(Census.HTML.Catalogue.title(of: entry.layer).lowercased()) layer."
            }.class(HTML.Site.Class.lead)
            HTML.p {
                HTML.a(href: .init(value: source)) { "Source on GitHub" }
                " · "
                HTML.a(href: .init(value: source + "#readme")) { "README" }
                " · "
                HTML.a(href: .init(value: Census.Pages.address(worklist: entry.repository))) {
                    work == 1 ? "1 item of work" : "\(Swift.Int(clamping: work)) items of work"
                }
            }
            HTML.h2 { "Use it" }
            HTML.Site.Code(dependency)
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
