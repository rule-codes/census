#if HTML
    public import Census
    import Census_API
    public import HTML
    import Tagged

    extension Census.HTML {
        /// A work list: one row per item, lowest package first, then by rule or signal, with what is done about it.
        public struct Worklist: Sendable {
            let summary: Swift.String
            let table: Table

            public init(_ worklist: Census.Worklist) {
                summary = Swift.String(worklist.items.count) + " items in " + Swift.String(Swift.Set(worklist.items.map(\.package)).count) + " packages."
                table = Table(
                    heads: ["Package", "Rule or signal", "Action", "Detail"],
                    rows: worklist.items.map { item in
                        Row(cells: [item.package.underlying, item.source.description, item.action, item.detail], link: (0, Self.address(of: item.package)))
                    }
                )
            }
        }
    }

    extension Census.HTML.Worklist: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            table
        }
    }

    extension Census.HTML.Worklist {
        /// The page of the repository a package lies in: the first two components of its path.
        static func address(of package: Census.Package.ID) -> Swift.String {
            let components = package.underlying.split(separator: "/").prefix(2).joined(separator: "/")
            return Census.Pages.address(worklist: Census.Repository.ID(components))
        }
    }
#endif
