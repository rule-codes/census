#if HTML
    public import Census
    import Census_API
    public import HTML
    public import HTML_CSS
    import IETF_RFC_5646
    import ISO_639

    extension Census.HTML {
        /// A whole page in its setting: the site's frame, then the links between the census's pages, the link to the
        /// page's JSON copy, its title and its content.
        public struct Document<Content: HTML.View & Sendable>: Sendable {
            let title: Swift.String
            let copy: Swift.String
            let setting: HTML.Site.Setting
            let content: Content

            public init(title: Swift.String, copy: Swift.String, setting: HTML.Site.Setting = Census.HTML.setting, content: Content) {
                self.title = title
                self.copy = copy
                self.setting = setting
                self.content = content
            }
        }
    }

    extension Census.HTML {
        /// The census served by itself: the plain theme, and a frame that names the census and leads to its catalogue.
        public static let setting = HTML.Site.Setting(mark: .init("census", to: Census.Pages.address(catalogue: nil)))
    }

    extension Census.HTML.Document: HTML.View {
        public var body: some HTML.View {
            HTML.Site.Document(
                setting.site,
                title: "\(title) · \(setting.frame.mark.label)",
                language: IETF.RFC.`5646`.Tag(language: .en)
            ) {
                HTML.Site.Frame.View(setting.frame, width: .wide, current: Census.Pages.address(catalogue: nil)) {
                    HTML.nav {
                        HTML.a(href: .init(value: Census.Pages.address(catalogue: nil))) { "Packages" }
                        " · "
                        HTML.a(href: .init(value: Census.Pages.address(status: .page))) { "Status" }
                        " · "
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
                    .class(HTML.Site.Class.soft)
                    HTML.h1 { title }
                    content
                }
            }
        }
    }
#endif
