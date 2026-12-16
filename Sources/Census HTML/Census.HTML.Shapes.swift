#if HTML
    public import Census
    import Census_Routing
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
                    + Swift.String(report.unread.count) + " repositories are not read for their shapes yet. "
                    + Swift.String(report.shapes.count { $0.types.count >= 3 && $0.verdict == nil })
                    + " shapes that three or more types share have no verdict yet."
                groups = Table(
                    heads: ["Types", "Kind", "Shape", "Declared as", "Verdict"],
                    rows: report.shapes.map { shape in
                        Row(
                            cells: [
                                Swift.String(shape.types.count),
                                shape.kind.rawValue,
                                shape.text,
                                shape.types.map { $0.path.description + " (" + $0.repository.underlying + ")" }.joined(separator: ", "),
                                Census.HTML.Namesakes.text(of: shape.verdict),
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
