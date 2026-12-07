#if HTML
    public import Census
    import Census_API
    public import HTML
    import HTML_CSS
    import Tagged

    extension Census.HTML {
        /// The catalogue: how many libraries there are, a form that finds one by name, the layers as links, and one
        /// table per layer of the libraries shown.
        public struct Catalogue: Sendable {
            let shown: Census.Catalogue
            let whole: Census.Catalogue
            let layer: Census.Layer?
            let name: Swift.String?

            /// `shown` is what was asked, of `layer` and `name`; `whole` every library, which the counts are of.
            public init(
                _ shown: Census.Catalogue,
                of whole: Census.Catalogue,
                layer: Census.Layer? = nil,
                name: Swift.String? = nil
            ) {
                self.shown = shown
                self.whole = whole
                self.layer = layer
                self.name = name
            }
        }
    }

    extension Census.HTML.Catalogue {
        /// The three places a library stands, lowest first: the layer that names each, its title and what it holds.
        static let places: [(layer: Census.Layer, title: Swift.String, holds: Swift.String)] = [
            (.atoms, "Atoms", "Small types that state one idea each. They depend on nothing above them."),
            (
                .standards, "Standards",
                "A specification written out as types: an RFC, an ISO norm, a W3C recommendation."
            ),
            (
                .compositions, "Compositions",
                "Atoms and standards joined into things you use: a server, a store, a renderer."
            ),
        ]

        /// The title of the place `layer` stands in.
        static func title(of layer: Census.Layer) -> Swift.String {
            places.first { $0.layer.rank == layer.rank }?.title ?? layer.description
        }

        /// The libraries shown that stand where `layer` stands, as a table.
        func table(of layer: Census.Layer) -> Census.HTML.Table {
            Census.HTML.Table(
                heads: ["Package", "What it is", "Products", "Depends on", "Used by"],
                rows: shown.entries.filter { $0.layer.rank == layer.rank }.map { entry in
                    Census.HTML.Row(
                        cells: [
                            entry.name, entry.description ?? "", Swift.String(entry.products.count), Swift.String(entry.takes.count),
                            Swift.String(entry.taken.count),
                        ],
                        link: (0, Census.Pages.address(entry: entry.repository))
                    )
                }
            )
        }

        /// How many libraries of every name stand where `layer` stands.
        func count(of layer: Census.Layer) -> Swift.Int {
            whole.entries.count { $0.layer.rank == layer.rank }
        }
    }

    extension Census.HTML.Catalogue: HTML.View {
        public var body: some HTML.View {
            HTML.p {
                "\(whole.entries.count) Swift packages in three layers. Each is a package of its own, with its own checks."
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
                Self.places.map { place in
                    HTML.span {
                        " · "
                        HTML.a(href: .init(value: Census.Pages.address(catalogue: place.layer))) {
                            "\(place.title) (\(count(of: place.layer)))"
                        }
                    }
                }
            }
            .class(HTML.Site.Class.soft)
            if shown.entries.isEmpty {
                HTML.p { "No package matches." }
            }
            Self.places.filter { place in shown.entries.contains { $0.layer.rank == place.layer.rank } }
                .map { place in
                    HTML.Tag.Element(tag: "section") {
                        HTML.h2 { place.title }
                        HTML.p { place.holds }.class(HTML.Site.Class.soft)
                        table(of: place.layer)
                    }
                }
        }
    }
#endif
