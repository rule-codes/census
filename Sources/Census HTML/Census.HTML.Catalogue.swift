#if HTML
    public import Census
    import Census_Routing
    public import GitHub
    public import HTML
    import HTML_CSS
    import Tagged

    extension Census.HTML {
        public struct Catalogue: Sendable {
            let shown: Census.Catalogue
            let whole: Census.Catalogue
            let `class`: Census.Repository.Class?
            let name: Swift.String?
            let platform: Census.Catalogue.Platform?
            let order: Census.Catalogue.Order
            let organizations: [GitHub.Owner.Login]
            let organization: GitHub.Owner.Login?
            let members: [Census.Placement]

            public init(
                _ shown: Census.Catalogue,
                of whole: Census.Catalogue,
                class: Census.Repository.Class? = nil,
                name: Swift.String? = nil,
                platform: Census.Catalogue.Platform? = nil,
                order: Census.Catalogue.Order = .name,
                organizations: [GitHub.Owner.Login] = [],
                organization: GitHub.Owner.Login? = nil,
                members: [Census.Placement] = []
            ) {
                self.shown = shown
                self.whole = whole
                self.class = `class`
                self.name = name
                self.platform = platform
                self.order = order
                self.organizations = organizations
                self.organization = organization
                self.members = members
            }
        }
    }

    extension Census.HTML.Catalogue {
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
            (.preInstitute, "On their way", "Libraries on their way into the fleet."),
        ]

        static func title(of stated: Census.Repository.Class) -> Swift.String {
            places.first { $0.class == stated }?.title ?? stated.description
        }

        static let orders: [(order: Census.Catalogue.Order, label: Swift.String)] = [
            (.name, "Name"),
            (.used, "Most used"),
            (.products, "Products"),
        ]

        static let platforms: [(platform: Census.Catalogue.Platform, label: Swift.String)] = [
            (.apple, "Apple"),
            (.linux, "Linux"),
            (.windows, "Windows"),
            (.embedded, "Embedded"),
        ]

        func table(of stated: Census.Repository.Class) -> Census.HTML.Table {
            Self.table(in: self, of: stated)
        }

        static func table(in catalogue: Self, of stated: Census.Repository.Class) -> Census.HTML.Table {
            Census.HTML.Table(
                heads: ["Package", "What it is"],
                rows: catalogue.shown.entries(of: stated, orderedBy: catalogue.order).map { entry in
                    Census.HTML.Row(cells: [entry.name, entry.description ?? ""], link: (0, Census.Pages.address(entry: entry.repository)))
                }
            )
        }

        func count(of stated: Census.Repository.Class) -> Swift.Int {
            Self.count(in: self, of: stated)
        }

        static func count(in catalogue: Self, of stated: Census.Repository.Class) -> Swift.Int {
            catalogue.whole.entries.count { $0.class == stated }
        }

        public static func organizations(of found: [Census.Placement]) -> [GitHub.Owner.Login] {
            var seen: Swift.Set<Swift.String> = []
            return found.map(\.organization)
                .filter { seen.insert($0.underlying.lowercased()).inserted }
                .sorted { $0.underlying.lowercased().utf8.lexicographicallyPrecedes($1.underlying.lowercased().utf8) }
        }

        public static func members(of found: [Census.Placement], in organization: GitHub.Owner.Login, name: Swift.String?) -> [Census.Placement] {
            let asked = name.map { $0.lowercased() }.flatMap { $0.isEmpty ? nil : $0 }
            return found.filter { placement in
                guard placement.belongs(in: organization) else { return false }
                guard let asked else { return true }
                return "\(placement.repository)".lowercased().contains(asked) || (placement.description?.lowercased().contains(asked) ?? false)
            }
            .sorted { "\($0.repository)".lowercased().utf8.lexicographicallyPrecedes("\($1.repository)".lowercased().utf8) }
        }

        static func label(of placement: Census.Placement) -> Swift.String {
            let slug = "\(placement.repository)"
            return slug.split(separator: "/").last.map(Swift.String.init) ?? slug
        }

        var membersTable: Census.HTML.Table { Self.membersTable(in: self) }

        static func membersTable(in catalogue: Self) -> Census.HTML.Table {
            let upstream = catalogue.members.contains { $0.statement.upstream != nil }
            return Census.HTML.Table(
                heads: ["Package", "What it is"] + (upstream ? ["Library and version"] : []),
                rows: catalogue.members.map { placement in
                    let repository = Census.Repository.ID("\(placement.repository)")
                    let held = catalogue.whole.entry(of: repository) != nil
                    var cells = [label(of: placement), placement.description ?? ""]
                    if upstream {
                        cells.append(([placement.statement.upstream] + [placement.statement.matches]).compactMap { $0 }.joined(separator: " "))
                    }
                    return Census.HTML.Row(
                        cells: cells,
                        link: (0, held ? Census.Pages.address(entry: repository) : "https://github.com/\(placement.repository)")
                    )
                }
            )
        }
    }

    extension Census.HTML.Catalogue: HTML.View {
        public var body: some HTML.View {
            HTML.form(action: .init(Census.Pages.address(catalogue: nil)), method: .get) {
                if let organization {
                    HTML.input.hidden(name: "organization", value: .init(organization.underlying))
                }
                if let stated = self.class {
                    HTML.input.hidden(name: "class", value: .init(stated.description))
                }
                if let platform {
                    HTML.input.hidden(name: "platform", value: .init(platform.rawValue))
                }
                if order != .name {
                    HTML.input.hidden(name: "sort", value: .init(order.rawValue))
                }
                HTML.input.search(
                    name: "name",
                    value: .init(name ?? ""),
                    placeholder: "Find a package by name, description or product"
                )
                .attribute("aria-label", "Find a package by name, description or product")
                .class(HTML.Site.Class.field)
                " "
                HTML.button(type: .submit) { "Find" }.class(HTML.Site.Class.action)
            }
            HTML.p {
                if self.class == nil && organization == nil {
                    HTML.strong { "All" }
                } else {
                    HTML.a(href: .init(value: Census.Pages.address(catalogue: nil, name: name, platform: platform, order: order))) { "All" }
                }
                Self.places.filter { count(of: $0.class) > 0 }.map { place in
                    HTML.span {
                        " · "
                        if self.class == place.class && organization == nil {
                            HTML.strong { place.title }
                        } else {
                            HTML.a(href: .init(value: Census.Pages.address(catalogue: place.class, name: name, platform: platform, order: order))) {
                                place.title
                            }
                        }
                    }
                }
                organizations.map { offered in
                    HTML.span {
                        " · "
                        if organization?.underlying.lowercased() == offered.underlying.lowercased() {
                            HTML.strong { offered.underlying }
                        } else {
                            HTML.a(href: .init(value: Census.Pages.address(catalogue: nil, name: name, organization: offered))) { offered.underlying }
                        }
                    }
                }
            }
            .class(HTML.Site.Class.soft)
            if organization == nil {
                HTML.p {
                    "Platform: "
                    if platform == nil {
                        HTML.strong { "All" }
                    } else {
                        HTML.a(href: .init(value: Census.Pages.address(catalogue: self.class, name: name, platform: nil, order: order))) { "All" }
                    }
                    Self.platforms.map { choice in
                        HTML.span {
                            " · "
                            if choice.platform == platform {
                                HTML.strong { choice.label }
                            } else {
                                HTML.a(
                                    href: .init(value: Census.Pages.address(catalogue: self.class, name: name, platform: choice.platform, order: order))
                                ) {
                                    choice.label
                                }
                            }
                        }
                    }
                    " · Order: "
                    Self.orders.enumerated().map { index, choice in
                        HTML.span {
                            if index > 0 { " · " }
                            if choice.order == order {
                                HTML.strong { choice.label }
                            } else {
                                HTML.a(
                                    href: .init(value: Census.Pages.address(catalogue: self.class, name: name, platform: platform, order: choice.order))
                                ) {
                                    choice.label
                                }
                            }
                        }
                    }
                }
                .class(HTML.Site.Class.soft)
            }
            if let organization {
                if members.isEmpty {
                    HTML.p { "No package matches." }
                } else {
                    HTML.section {
                        HTML.h2 { organization.underlying }
                        membersTable
                    }
                }
            } else {
                if shown.entries.isEmpty {
                    HTML.p { "No package matches." }
                }
                Self.places.filter { place in shown.entries.contains { $0.class == place.class } }
                    .map { place in
                        HTML.section {
                            HTML.h2 { place.title }
                            HTML.p { place.holds }.class(HTML.Site.Class.soft)
                            table(of: place.class)
                        }
                    }
            }
            HTML.p {
                HTML.a(href: .init(value: Census.Pages.Page.status.address)) { "How the packages stand" }
                ": their number by class, their depth and their checks."
            }
            .class(HTML.Site.Class.soft)
        }
    }
#endif
