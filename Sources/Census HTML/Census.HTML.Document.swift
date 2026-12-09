#if HTML
    public import Census
    import Census_API
    public import HTML
    public import HTML_CSS
    public import HTML_Site
    import IETF_RFC_5646
    import ISO_639

    extension Census.HTML {
        /// A whole page in its setting: the site's frame, then the links between the census's pages and to the
        /// page's JSON copy as a row of chips, its title and its content. `current` is the address of the place
        /// the page belongs to, which the sidebar and the chips mark.
        public struct Document<Content: HTML.View & Sendable>: Sendable {
            let title: Swift.String
            let copy: Swift.String
            let setting: HTML.Site.Setting
            let current: Swift.String
            let content: Content

            public init(
                title: Swift.String,
                copy: Swift.String,
                setting: HTML.Site.Setting = Census.HTML.setting,
                current: Swift.String? = nil,
                content: Content
            ) {
                self.title = title
                self.copy = copy
                self.setting = setting
                self.current = current ?? Census.Pages.address(catalogue: nil)
                self.content = content
            }
        }
    }

    extension Census.HTML {
        /// The census served by itself: the plain theme, and a sidebar that names the census and leads to its catalogue.
        public static let setting = HTML.Site.Setting(
            mark: .init("census", to: Census.Pages.address(catalogue: nil)),
            labels: .init(name: "Menu", toggle: "Hide or show the sidebar", close: "Close the menu", account: "Your menu", guest: "Guest", absent: "Not signed in")
        )

        /// The links between the census's pages.
        static let sections: [HTML.Site.Link] = [
            .init("Packages", to: Census.Pages.address(catalogue: nil)),
            .init("Status", to: Census.Pages.address(status: .page)),
            .init("Work list", to: Census.Pages.address(worklist: nil)),
            .init("Findings", to: Census.Pages.address(findings: nil)),
            .init("Thinning", to: Census.Pages.address(thinning: nil)),
            .init("Runs", to: Census.Pages.address(runs: .page)),
            .init("Checks", to: Census.Pages.address(checks: nil)),
            .init("Lint", to: Census.Pages.address(lint: nil)),
        ]
    }

    extension Census.HTML.Document: HTML.View {
        public var body: some HTML.View {
            HTML.Site.Document(
                setting.site,
                title: "\(title) · \(setting.frame.sidebar.mark.label)",
                language: IETF.RFC.`5646`.Tag(language: .en)
            ) {
                HTML.Site.Frame.View(setting.frame, width: .wide, current: current) {
                    HTML.Site.Chips(Census.HTML.sections + [.init("JSON", to: copy)], current: current)
                    HTML.h1 { title }
                    content
                }
            }
        }
    }
#endif
