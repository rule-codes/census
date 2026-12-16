#if HTML
    public import Census
    import Census_Routing
    public import HTML
    public import HTML_CSS
    public import HTML_Site
    import IETF_RFC_5646
    import ISO_639

    extension Census.HTML {
        public struct Document<Content: HTML.View & Sendable>: Sendable {
            let title: Swift.String
            let copy: Swift.String
            let setting: HTML.Site.Setting
            let current: Swift.String
            let tabs: Swift.Bool
            let content: Content

            public init(
                title: Swift.String,
                copy: Swift.String,
                setting: HTML.Site.Setting = Census.HTML.setting,
                current: Swift.String? = nil,
                tabs: Swift.Bool = true,
                content: Content
            ) {
                self.title = title
                self.copy = copy
                self.setting = setting
                self.current = current ?? Census.Pages.address(catalogue: nil)
                self.tabs = tabs
                self.content = content
            }
        }
    }

    extension Census.HTML {
        public static let setting = HTML.Site.Setting(
            mark: .init("census", to: Census.Pages.address(catalogue: nil)),
            labels: .init(name: "Menu", toggle: "Hide or show the sidebar", close: "Close the menu", account: "Your menu", guest: "Guest", absent: "Not signed in")
        )

        static let sections: [HTML.Site.Link] = [
            .init("Packages", to: Census.Pages.address(catalogue: nil)),
            .init("Status", to: Census.Pages.Page.status.address),
            .init("Work list", to: Census.Pages.address(worklist: nil)),
            .init("Findings", to: Census.Pages.address(findings: nil)),
            .init("Thinning", to: Census.Pages.address(thinning: nil)),
            .init("Roles", to: Census.Pages.address(roles: nil)),
            .init("Namesakes", to: Census.Pages.address(namesakes: nil)),
            .init("Shapes", to: Census.Pages.address(shapes: nil)),
            .init("Locks", to: Census.Pages.address(locks: nil)),
            .init("Loosened tests", to: Census.Pages.address(loosenings: nil)),
            .init("Runs", to: Census.Pages.Page.runs.address),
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
                    if tabs {
                        HTML.Site.Chips(Census.HTML.sections + [.init("JSON", to: copy)], current: current)
                    }
                    HTML.h1 { title }
                    content
                }
            }
        }
    }
#endif
