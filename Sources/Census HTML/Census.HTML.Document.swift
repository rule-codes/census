#if HTML
    public import Census
    import Census_API
    public import HTML
    import W3C_CSS
    import W3C_CSS_Alignment
    import W3C_CSS_Backgrounds
    import W3C_CSS_Box_Model
    import W3C_CSS_Color
    import W3C_CSS_Fonts
    import W3C_CSS_Media_Queries
    import W3C_CSS_Selectors
    import W3C_CSS_Syntax
    import W3C_CSS_Text
    import W3C_CSS_Values

    extension Census.HTML {
        /// A whole page: its title, the links between the census's pages, the link to its JSON copy, and its content.
        public struct Document<Content: HTML.View & Sendable>: Sendable {
            let title: Swift.String
            let copy: Swift.String
            let content: Content

            public init(title: Swift.String, copy: Swift.String, content: Content) {
                self.title = title
                self.copy = copy
                self.content = content
            }
        }
    }

    extension Census.HTML.Document: HTML.View {
        public var body: some HTML.View {
            HTML.Doctype()
            HTML.html {
                HTML.head {
                    HTML.meta(charset: "utf-8")
                    HTML.meta(name: .viewport, content: "width=device-width, initial-scale=1")
                    HTML.Title.Element { "\(title) · census · rule.codes" }
                    HTML.Tag.Element(for: HTML.Style.Element.self) { Self.sheet.description }
                }
                HTML.Tag.Element(for: HTML.Body.Element.self) {
                    HTML.nav {
                        HTML.a(href: .init(value: Census.Pages.address(worklist: nil))) { "Work list" }
                        " · "
                        HTML.a(href: .init(value: Census.Pages.address(findings: nil))) { "Findings" }
                        " · "
                        HTML.a(href: .init(value: Census.Pages.address(runs: .page))) { "Runs" }
                        " · "
                        HTML.a(href: .init(value: Census.Pages.address(checks: nil))) { "Checks" }
                        " · "
                        HTML.a(href: .init(value: Census.Pages.address(lint: nil))) { "Lint" }
                        " · "
                        HTML.a(href: .init(value: copy)) { "JSON" }
                    }
                    HTML.h1 { title }
                    content
                }
            }
            .attribute("lang", "en")
        }

        /// The page's few rules of style, kept in the page so that it needs no second request.
        static var sheet: W3C.CSS.Stylesheet {
            [
                .style(
                    .type("body"),
                    [
                        W3C.CSS.FontSize.lengthPercentage(.px(15)).declaration,
                        W3C.CSS.LineHeight.multiple(1.5).declaration,
                        W3C.CSS.FontFamily.families([.generic(.systemUi), .generic(.sansSerif)]).declaration,
                        W3C.CSS.Margin.sides(.rem(2), .auto, .rem(2), .auto).declaration,
                        W3C.CSS.MaxWidth.lengthPercentage(.rem(72)).declaration,
                        W3C.CSS.Padding.verticalHorizontal(.px(0), .rem(1)).declaration,
                        W3C.CSS.Color.Property.color(.hex("1d1d1f")).declaration,
                        W3C.CSS.BackgroundColor.color(.hex("fff")).declaration,
                    ]
                ),
                .at(
                    .init(
                        W3C.CSS.Media.dark,
                        [
                            .style(
                                .type("body"),
                                [
                                    W3C.CSS.Color.Property.color(.hex("f5f5f7")).declaration,
                                    W3C.CSS.BackgroundColor.color(.hex("111")).declaration,
                                ]
                            ),
                            .style(.type("a"), [W3C.CSS.Color.Property.color(.hex("6cb4ff")).declaration]),
                        ]
                    )
                ),
                .style(
                    .type("table"),
                    [
                        W3C.CSS.BorderCollapse.collapse.declaration,
                        W3C.CSS.Width.lengthPercentage(.percent(100)).declaration,
                    ]
                ),
                .style(
                    [.type("th"), .type("td")],
                    [
                        W3C.CSS.TextAlign.left.declaration,
                        W3C.CSS.VerticalAlign.top.declaration,
                        W3C.CSS.Padding.verticalHorizontal(.rem(0.3), .rem(0.6)).declaration,
                        W3C.CSS.BorderBottom(.px(1), .solid, .hex("8884")).declaration,
                    ]
                ),
                .style(.type("nav"), [W3C.CSS.MarginBottom.lengthPercentage(.rem(1)).declaration]),
                .style(
                    .type("code"),
                    [
                        W3C.CSS.FontSize.lengthPercentage(.px(13)).declaration,
                        W3C.CSS.FontFamily.families([.generic(.uiMonospace), .generic(.monospace)]).declaration,
                    ]
                ),
            ]
        }
    }
#endif
