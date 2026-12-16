#if IETF_RFC_9110
    public import Census
    public import Coder
    public import HTTP
    public import HTTP_Router
    import GitHub
    import Tagged

    extension Census.Pages.Page.Shown {
        public struct Fields: Swift.Sendable {
            public init() {}
        }
    }

    extension Census.Pages.Page.Shown.Fields: Coding {
        public typealias Input = HTTP.Router.Request
        public typealias Output = Census.Pages.Page.Shown
        public typealias Buffer = HTTP.Router.Request
        public typealias Failure = HTTP.Router.Error

        @Coder.Builder<HTTP.Router.Request, HTTP.Router.Request>
        public var body: some HTTP.Router.`Protocol`<Census.Pages.Page.Shown> {
            Self.parts.map(
                to: { parts in
                    Census.Pages.Page.Shown(organization: parts.first.first, platform: parts.first.second, order: parts.second)
                },
                from: { shown in Pair(Pair(shown.organization, shown.platform), shown.order) }
            )
        }

        @Coder.Builder<HTTP.Router.Request, HTTP.Router.Request>
        static var parts: some HTTP.Router.`Protocol`<Pair<Pair<GitHub.Owner.Login?, Census.Catalogue.Platform?>, Census.Catalogue.Order?>> {
            HTTP.Query.Field<Swift.String>.Optional("organization").map(
                to: { text in text.map { GitHub.Owner.Login($0) } },
                from: { login in login?.underlying }
            )
            HTTP.Query.Field<Census.Catalogue.Platform>.Optional("platform")
            HTTP.Query.Field<Census.Catalogue.Order>.Optional("sort")
        }
    }
#endif
