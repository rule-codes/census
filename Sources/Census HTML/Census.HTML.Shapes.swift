#if HTML
    public import Census
    import Census_API
    public import HTML
    import Tagged

    extension Census.HTML {
        public struct Shapes: Sendable {
            let summary: Swift.String
            let groups: Table

            public init(_ report: Census.Shape.Report) {
                let types = report.shapes.reduce(0) { $0 + $1.types.count }
                summary =
                    Swift.String(report.shapes.count) + " shapes are shared by " + Swift.String(types)
                    + " types of different repositories under different names. "
                    + Swift.String(report.unread.count) + " repositories are not read for their shapes yet."
                groups = Table(
                    heads: ["Types", "Kind", "Shape", "Declared as"],
                    rows: report.shapes.map { shape in
                        Row(
                            cells: [
                                Swift.String(shape.types.count),
                                shape.kind.rawValue,
                                shape.text,
                                shape.types.map { $0.path.description + " (" + $0.repository.underlying + ")" }.joined(separator: ", "),
                            ],
                            link: nil
                        )
                    },
                    numbers: [0]
                )
            }
        }
    }

    extension Census.HTML.Shapes: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            groups
        }
    }
#endif
