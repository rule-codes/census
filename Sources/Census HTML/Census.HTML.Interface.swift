#if HTML
    public import Census
    import Census_Routing
    import Git
    public import HTML
    import HTML_CSS
    import Tagged

    extension Census.HTML {
        public struct Interface: Sendable {
            let summary: Swift.String
            let modules: [Module]

            public init(_ interface: Census.Interface) {
                let names = interface.modules
                summary =
                    Swift.String(interface.symbols.count) + " public symbols in " + Swift.String(names.count)
                    + (names.count == 1 ? " module" : " modules") + ", read from the symbol graph of "
                    + interface.repository.underlying + " at " + interface.head.description
                    + (interface.platform.isEmpty ? "" : " on " + interface.platform) + "."
                modules = names.map { name in
                    Module(
                        name: name,
                        text: interface.symbols.filter { $0.module == name }.map { symbol in
                            ([symbol.declaration] + symbol.conformances.map { "    conforms to " + $0 }).joined(separator: "\n")
                        }.joined(separator: "\n\n")
                    )
                }
            }
        }
    }

    extension Census.HTML.Interface: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }.class(HTML.Site.Class.lead)
            HTML.ForEach(modules, id: \.name) { module in
                HTML.h2 { module.name }
                HTML.Site.Code(module.text, copy: "Copy")
            }
        }
    }
#endif
