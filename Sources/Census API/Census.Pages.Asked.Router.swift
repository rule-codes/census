#if IETF_RFC_9110
    public import Census
    public import Coder
    public import HTTP
    public import HTTP_Router
    import Census_Routing
    import HTTP_Router_Interface
    import Optic

    extension Census.Pages.Asked {
        public struct Router: Swift.Sendable {
            public init() {}
        }
    }

    extension Census.Pages.Asked.Router: Coding {
        public typealias Input = HTTP.Router.Request
        public typealias Output = Census.Pages.Asked
        public typealias Buffer = HTTP.Router.Request
        public typealias Failure = HTTP.Router.Error

        @HTTP.Router.Builder<Census.Pages.Asked>
        public var body: some HTTP.Router.`Protocol`<Census.Pages.Asked> {
            Optic.Case.Coder(Census.Pages.Asked.catalogue) {
                Census.Pages.Catalogue.router
                Census.Pages.Page.Shown.Fields()
            }
            Optic.Case.Coder(Census.Pages.Asked.copied) {
                Census.Pages.Copies()
            }
            Optic.Case.Coder(Census.Pages.Asked.shown) {
                Census.Pages.Page.router
            }
        }
    }

    extension Census.Pages.Asked {
        static var catalogue: Optic<Self, Self, Pair<Census.Pages.Call, Census.Pages.Page.Shown>, Pair<Census.Pages.Call, Census.Pages.Page.Shown>>.Prism {
            .init(
                embed: { parts in Self(call: parts.first, form: .json, shown: parts.second) },
                extract: { asked in
                    guard asked.form == .json, case .catalogue = asked.call else { return nil }
                    return Pair(asked.call, asked.shown)
                }
            )
        }

        static var copied: Optic<Self, Self, Census.Pages.Call, Census.Pages.Call>.Prism {
            .init(
                embed: { call in Self(call: call, form: .json) },
                extract: { asked in asked.form == .json ? asked.call : nil }
            )
        }

        static var shown: Optic<Self, Self, Census.Pages.Page, Census.Pages.Page>.Prism {
            .init(embed: { page in Self(page) }, extract: { asked in asked.page })
        }
    }

    extension Census.Pages.Asked: HTTP.Routable {
        public static var router: Router {
            return Router()
        }
    }
#endif
