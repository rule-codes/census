#if HTML
    import Cardinal
    public import Census
    import Git
    public import HTML
    import HTML_CSS
    import Tagged

    extension Census.HTML {
        // UNFROZEN: A page's parts; they change with the page.
        public struct Conformances: Sendable {
            let summary: Swift.String
            let table: Table

            public init(_ conformances: Census.Conformances) {
                summary =
                    conformances.state.rawValue + ": " + Swift.String(Swift.Int(clamping: conformances.types)) + " types; "
                    + Swift.String(Swift.Int(clamping: conformances.count("possible and missing"))) + " possible and missing, "
                    + Swift.String(Swift.Int(clamping: conformances.count("declared and inferred"))) + " declared and inferred, "
                    + Swift.String(conformances.unknown) + " not asked, " + Swift.String(conformances.absent)
                    + " absent on this platform. Read by rule codes conformances from " + conformances.repository.underlying
                    + " at " + conformances.head.description
                    + (conformances.platform.isEmpty ? "" : " on " + conformances.platform) + "."
                let ordered = conformances.findings + conformances.answers.filter(\.finding.isEmpty)
                table = Table(
                    heads: ["Target", "Type", "Conformance", "State", "Finding", "Message"],
                    rows: ordered.map { answer in
                        Row(
                            cells: [answer.target, answer.type, answer.conformance, answer.state, answer.finding, answer.message],
                            link: nil
                        )
                    }
                )
            }
        }
    }

    extension Census.HTML.Conformances: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }.class(HTML.Site.Class.lead)
            table
        }
    }
#endif
