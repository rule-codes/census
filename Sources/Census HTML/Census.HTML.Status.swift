#if HTML
    import Cardinal
    public import Census
    import Census_Routing
    public import HTML
    import HTML_CSS

    extension Census.HTML {
        public struct Status: Sendable {
            let status: Census.Status
            let table: Table
            let classes: Table
            let depths: Table

            public init(_ status: Census.Status, catalogue: Census.Catalogue = .init([])) {
                self.status = status
                classes = Table(
                    heads: ["Class", "Packages"],
                    rows: Census.HTML.Catalogue.places.compactMap { place in
                        let count = catalogue.entries.count { $0.class == place.class }
                        guard count > 0 else { return nil }
                        return Row(cells: [place.title, Swift.String(count)], link: (0, Census.Pages.address(catalogue: place.class)))
                    },
                    numbers: [1]
                )
                depths = Table(
                    heads: ["Package", "Class", "Depth", "Products", "Depends on", "Used by"],
                    rows: catalogue.entries.map { entry in
                        Row(
                            cells: [
                                entry.name, Census.HTML.Catalogue.title(of: entry.class), Swift.String(Swift.Int(clamping: entry.depth)),
                                Swift.String(entry.products.count), Swift.String(entry.takes.count), Swift.String(entry.taken.count),
                            ],
                            link: (0, Census.Pages.address(entry: entry.repository))
                        )
                    },
                    numbers: [2, 3, 4, 5]
                )
                table = Table(
                    heads: ["Check", "Green", "Red", "Excepted", "Not checked"],
                    rows: status.platforms.map { platform in
                        Row(
                            cells: [
                                platform.kind.description, Self.number(platform.green), Self.number(platform.red),
                                Self.number(platform.excepted),
                                Self.number(platform.unchecked),
                            ],
                            link: (0, Census.Pages.address(checks: nil, kind: platform.kind))
                        )
                    },
                    numbers: [1, 2, 3, 4]
                )
            }
        }
    }

    extension Census.HTML.Status {
        static func number(_ count: Cardinal) -> Swift.String {
            Swift.String(Swift.Int(clamping: count))
        }
    }

    extension Census.HTML.Status: HTML.View {
        public var body: some HTML.View {
            HTML.p { "\(Self.number(status.packages)) packages: how many of each class, how deep each sits, and what the latest check of each found." }
                .class(HTML.Site.Class.lead)
            HTML.h2 { "Checks" }
            if status.platforms.isEmpty {
                HTML.p { "No check is recorded yet." }
            } else {
                table
            }
            HTML.p {
                "Excepted means the package itself states that it is not built that way. What is still to do is on the "
                HTML.a(href: .init(value: Census.Pages.address(worklist: nil))) { "work list" }
                ": \(Self.number(status.work)) items."
            }
            HTML.h2 { "Classes" }
            classes
            HTML.h2 { "Depth" }
            HTML.p { "A package's depth is where it sits: 0 for one that depends on no package of the fleet, otherwise one more than its deepest dependency." }
                .class(HTML.Site.Class.soft)
            depths
        }
    }
#endif
