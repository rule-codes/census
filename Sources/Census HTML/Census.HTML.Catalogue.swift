#if HTML
    public import Census
    import Census_API
    public import HTML
    import HTML_CSS
    import Tagged

    extension Census.HTML {
        /// The catalogue: how many libraries there are, a form that finds one by name, the classes as links, and one
        /// table per class of the libraries shown, each with its depth.
        public struct Catalogue: Sendable {
            let shown: Census.Catalogue
            let whole: Census.Catalogue
            let `class`: Census.Repository.Class?
            let name: Swift.String?

            /// `shown` is what was asked, of `class` and `name`; `whole` every library, which the counts are of.
            public init(
                _ shown: Census.Catalogue,
                of whole: Census.Catalogue,
                class: Census.Repository.Class? = nil,
                name: Swift.String? = nil
            ) {
                self.shown = shown
                self.whole = whole
                self.class = `class`
                self.name = name
            }
        }
    }

    extension Census.HTML.Catalogue {
        /// The classes a library states, in the catalogue's order: the class, its title and what it holds.
        static let places: [(class: Census.Repository.Class, title: Swift.String, holds: Swift.String)] = [
            (.atom, "Atoms", "Small types that state one idea each, built from atoms alone."),
            (
                .standard, "Standards",
                "A specification written out as types: an RFC, an ISO norm, a W3C recommendation."
            ),
            (
                .composition, "Compositions",
                "Atoms and standards joined into things you use: a server, a store, a renderer."
            ),
            (.extensions, "Extensions", "An extension of one framework that depends on no package."),
            (.preRuleCodes, "On their way", "Libraries on their way to rule.codes."),
        ]

        /// The title of `class`.
        static func title(of stated: Census.Repository.Class) -> Swift.String {
            places.first { $0.class == stated }?.title ?? stated.description
        }

        /// The libraries shown of `class`, as a table.
        func table(of stated: Census.Repository.Class) -> Census.HTML.Table {
            Census.HTML.Table(
                heads: ["Package", "What it is", "Depth", "Products", "Depends on", "Used by"],
                rows: shown.entries.filter { $0.class == stated }.map { entry in
                    Census.HTML.Row(
                        cells: [
                            entry.name, entry.description ?? "", Swift.String(entry.depth), Swift.String(entry.products.count),
                            Swift.String(entry.takes.count), Swift.String(entry.taken.count),
                        ],
                        link: (0, Census.Pages.address(entry: entry.repository))
                    )
                }
            )
        }

        /// How many libraries of every name are of `class`.
        func count(of stated: Census.Repository.Class) -> Swift.Int {
            whole.entries.count { $0.class == stated }
        }
    }

    extension Census.HTML.Catalogue: HTML.View {
        public var body: some HTML.View {
            HTML.p {
                "\(whole.entries.count) Swift packages. Each is a package of its own, with its own checks; its depth is where it sits: 0 for one that depends on no package of the fleet."
            }
            .class(HTML.Site.Class.lead)
            HTML.Tag.Element(tag: "form") {
                HTML.Tag.Element<Never>(tag: "input")
                    .attribute("type", "search")
                    .attribute("name", "name")
                    .attribute("value", name ?? "")
                    .attribute("placeholder", "Find a package by name")
                    .attribute("aria-label", "Find a package by name")
                    .class(HTML.Site.Class.field)
                " "
                HTML.Tag.Element(tag: "button") { "Find" }.attribute("type", "submit").class(
                    HTML.Site.Class.action
                )
            }
            .attribute("method", "get")
            .attribute("action", Census.Pages.address(catalogue: nil))
            HTML.p {
                HTML.a(href: .init(value: Census.Pages.address(catalogue: nil))) {
                    "All (\(whole.entries.count))"
                }
                Self.places.filter { count(of: $0.class) > 0 }.map { place in
                    HTML.span {
                        " · "
                        HTML.a(href: .init(value: Census.Pages.address(catalogue: place.class))) {
                            "\(place.title) (\(count(of: place.class)))"
                        }
                    }
                }
            }
            .class(HTML.Site.Class.soft)
            if shown.entries.isEmpty {
                HTML.p { "No package matches." }
            }
            Self.places.filter { place in shown.entries.contains { $0.class == place.class } }
                .map { place in
                    HTML.Tag.Element(tag: "section") {
                        HTML.h2 { place.title }
                        HTML.p { place.holds }.class(HTML.Site.Class.soft)
                        table(of: place.class)
                    }
                }
        }
    }
#endif
