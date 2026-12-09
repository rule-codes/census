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
            let platform: Census.Catalogue.Platform?
            let order: Census.Catalogue.Order

            /// `shown` is what was asked, of `class`, `name` and `platform`; `whole` every library, which the counts are of.
            public init(
                _ shown: Census.Catalogue,
                of whole: Census.Catalogue,
                class: Census.Repository.Class? = nil,
                name: Swift.String? = nil,
                platform: Census.Catalogue.Platform? = nil,
                order: Census.Catalogue.Order = .name
            ) {
                self.shown = shown
                self.whole = whole
                self.class = `class`
                self.name = name
                self.platform = platform
                self.order = order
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

        /// The orders a reader may choose, with their labels.
        static let orders: [(order: Census.Catalogue.Order, label: Swift.String)] = [
            (.name, "Name"),
            (.used, "Most used"),
            (.depth, "Depth"),
            (.products, "Products"),
        ]

        /// The target platforms a reader may filter by, with their labels.
        static let platforms: [(platform: Census.Catalogue.Platform, label: Swift.String)] = [
            (.apple, "Apple"),
            (.linux, "Linux"),
            (.windows, "Windows"),
            (.embedded, "Embedded"),
        ]

        /// How many libraries of every name target `platform`.
        func count(for platform: Census.Catalogue.Platform) -> Swift.Int {
            whole.entries.count { $0.supports(platform) }
        }

        /// The libraries shown of `class`, as a table.
        func table(of stated: Census.Repository.Class) -> Census.HTML.Table {
            Census.HTML.Table(
                heads: ["Package", "What it is", "Depth", "Products", "Depends on", "Used by"],
                rows: shown.entries(of: stated, orderedBy: order).map { entry in
                    Census.HTML.Row(
                        cells: [
                            entry.name, entry.description ?? "", Swift.String(entry.depth), Swift.String(entry.products.count),
                            Swift.String(entry.takes.count), Swift.String(entry.taken.count),
                        ],
                        link: (0, Census.Pages.address(entry: entry.repository))
                    )
                },
                numbers: [2, 3, 4, 5]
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
                if let stated = self.class {
                    HTML.Tag.Element<Never>(tag: "input")
                        .attribute("type", "hidden")
                        .attribute("name", "class")
                        .attribute("value", stated.description)
                }
                if let platform {
                    HTML.Tag.Element<Never>(tag: "input")
                        .attribute("type", "hidden")
                        .attribute("name", "platform")
                        .attribute("value", platform.rawValue)
                }
                if order != .name {
                    HTML.Tag.Element<Never>(tag: "input")
                        .attribute("type", "hidden")
                        .attribute("name", "sort")
                        .attribute("value", order.rawValue)
                }
                HTML.Tag.Element<Never>(tag: "input")
                    .attribute("type", "search")
                    .attribute("name", "name")
                    .attribute("value", name ?? "")
                    .attribute("placeholder", "Find a package by name, description or product")
                    .attribute("aria-label", "Find a package by name, description or product")
                    .class(HTML.Site.Class.field)
                " "
                HTML.Tag.Element(tag: "button") { "Find" }.attribute("type", "submit").class(
                    HTML.Site.Class.action
                )
            }
            .attribute("method", "get")
            .attribute("action", Census.Pages.address(catalogue: nil))
            HTML.p {
                if self.class == nil {
                    HTML.strong { "All (\(whole.entries.count))" }
                } else {
                    HTML.a(href: .init(value: Census.Pages.address(catalogue: nil, name: name, platform: platform, order: order))) {
                        "All (\(whole.entries.count))"
                    }
                }
                Self.places.filter { count(of: $0.class) > 0 }.map { place in
                    HTML.span {
                        " · "
                        if self.class == place.class {
                            HTML.strong { "\(place.title) (\(count(of: place.class)))" }
                        } else {
                            HTML.a(href: .init(value: Census.Pages.address(catalogue: place.class, name: name, platform: platform, order: order))) {
                                "\(place.title) (\(count(of: place.class)))"
                            }
                        }
                    }
                }
            }
            .class(HTML.Site.Class.soft)
            HTML.p {
                "Platform: "
                if platform == nil {
                    HTML.strong { "All" }
                } else {
                    HTML.a(href: .init(value: Census.Pages.address(catalogue: self.class, name: name, platform: nil, order: order))) {
                        "All"
                    }
                }
                Self.platforms.map { choice in
                    HTML.span {
                        " · "
                        if choice.platform == platform {
                            HTML.strong { "\(choice.label) (\(count(for: choice.platform)))" }
                        } else {
                            HTML.a(
                                href: .init(
                                    value: Census.Pages.address(
                                        catalogue: self.class,
                                        name: name,
                                        platform: choice.platform,
                                        order: order
                                    )
                                )
                            ) {
                                "\(choice.label) (\(count(for: choice.platform)))"
                            }
                        }
                    }
                }
            }
            .class(HTML.Site.Class.soft)
            HTML.p {
                "Order: "
                Self.orders.enumerated().map { index, choice in
                    HTML.span {
                        if index > 0 { " · " }
                        if choice.order == order {
                            HTML.strong { choice.label }
                        } else {
                            HTML.a(
                                href: .init(
                                    value: Census.Pages.address(
                                        catalogue: self.class,
                                        name: name,
                                        platform: platform,
                                        order: choice.order
                                    )
                                )
                            ) {
                                choice.label
                            }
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
