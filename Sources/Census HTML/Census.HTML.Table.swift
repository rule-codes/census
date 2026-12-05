#if HTML
    public import Census
    public import HTML

    extension Census.HTML {
        /// A list of rows: each row's linked cell first, then its other cells, separated by a dash.
        public struct Table: Swift.Sendable {
            let heads: [Swift.String]
            let rows: [Row]
        }
    }

    extension Census.HTML.Table {
        /// What a row says beside its link: its other cells, in order.
        static func rest(_ row: Census.HTML.Row) -> Swift.String {
            row.cells.enumerated().filter { $0.offset != row.link?.cell }.map(\.element).map { " — " + $0 }.joined()
        }

        /// What a row's link says.
        static func linked(_ row: Census.HTML.Row) -> Swift.String {
            row.link.map { row.cells[$0.cell] } ?? ""
        }
    }

    extension Census.HTML.Table {
        /// Each row as one link: its linked cell, then the others.
        var items: [Census.HTML.Link] {
            rows.map { Census.HTML.Link(address: $0.link?.address ?? "", label: Self.linked($0) + Self.rest($0)) }
        }
    }

    extension Census.HTML.Table: HTML.View {
        public var body: some HTML.View {
            HTML.p { heads.joined(separator: " — ") }
            HTML.ul {
                items.map { item in HTML.li { HTML.a(href: .init(value: item.address)) { item.label } } }
            }
        }
    }
#endif
