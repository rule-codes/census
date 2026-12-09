#if HTML
    public import Census
    public import HTML
    import HTML_CSS

    extension Census.HTML {
        /// A table of rows as text: one head per column, and in each row at most one cell that is a link.
        public struct Table: Swift.Sendable {
            let heads: [Swift.String]
            let rows: [Row]
            let numbers: Swift.Set<Swift.Int>

            init(heads: [Swift.String], rows: [Row], numbers: Swift.Set<Swift.Int> = []) {
                self.heads = heads
                self.rows = rows
                self.numbers = numbers
            }
        }
    }

    extension Census.HTML.Table: HTML.View {
        public var body: some HTML.View {
            HTML.Site.Table(heads, numbers: numbers) {
                rows.map { row in
                    HTML.tr {
                        row.cells.indices.map { index in
                            HTML.Site.Cell(index < heads.count ? heads[index] : "") {
                                if let link = row.link, link.cell == index {
                                    HTML.a(href: .init(value: link.address)) { row.cells[index] }
                                } else {
                                    row.cells[index]
                                }
                            }
                            .attribute("class", numbers.contains(index) ? HTML.Site.Class.number.rawValue : nil)
                        }
                    }
                }
            }
        }
    }
#endif
