#if HTML
    import Cardinal
    public import Census
    import Census_API
    public import HTML
    import HTML_CSS

    extension Census.HTML {
        /// How the catalogue's libraries stand: one row per kind of check, and where the work that is left is listed.
        public struct Status: Sendable {
            let status: Census.Status
            let table: Table

            public init(_ status: Census.Status) {
                self.status = status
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
        /// A count as a page shows it.
        static func number(_ count: Cardinal) -> Swift.String {
            Swift.String(Swift.Int(clamping: count))
        }
    }

    extension Census.HTML.Status: HTML.View {
        public var body: some HTML.View {
            HTML.p { "\(Self.number(status.packages)) packages. Below: what the latest check of each package found, on each kind of build." }
                .class(HTML.Site.Class.lead)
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
        }
    }
#endif
