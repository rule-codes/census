#if IETF_RFC_9110
    public import Census
    public import Census_Routing
    public import Coder
    public import GitHub
    import HTTP
    import HTTP_Router
    import HTTP_Router_Interface
    public import IETF_RFC_9110
    import Optic

    extension Census.Pages {
        // UNFROZEN: A request's parts; gains a field for each new way a page is shown.
        public struct Asked: Swift.Sendable, Swift.Equatable {
            public let call: Call
            public let form: Form
            public let order: Census.Catalogue.Order?
            public let platform: Census.Catalogue.Platform?
            public let organization: GitHub.Owner.Login?

            public init(
                call: Call,
                form: Form,
                order: Census.Catalogue.Order? = nil,
                platform: Census.Catalogue.Platform? = nil,
                organization: GitHub.Owner.Login? = nil
            ) {
                self.call = call
                self.form = form
                self.order = order
                self.platform = platform
                self.organization = organization
            }
        }
    }

    extension Census.Pages.Asked {
        public init(_ page: Census.Pages.Page) {
            guard case .catalogue(_, _, let shown) = page else {
                self.init(call: page.call, form: .page)
                return
            }
            self.init(call: page.call, form: .page, shown: shown)
        }

        init(call: Census.Pages.Call, form: Census.Pages.Form, shown: Census.Pages.Page.Shown) {
            self.init(call: call, form: form, order: shown.order, platform: shown.platform, organization: shown.organization)
        }

        public var shown: Census.Pages.Page.Shown {
            .init(organization: organization, platform: platform, order: order)
        }

        public var page: Census.Pages.Page? {
            guard form == .page else { return nil }
            return Census.Pages.Page(call, shown: shown)
        }

        public var copy: Swift.String {
            Self(call: call, form: .json, shown: shown).address
        }

        public var address: Swift.String {
            do throws(HTTP.Router.Error) {
                return try printed
            } catch {
                return Census.Pages.root
            }
        }
    }

    extension Census.Pages.Page {
        public var copy: Swift.String {
            Census.Pages.Asked(self).copy
        }
    }

    extension Census.Pages.Asked {
        public init?<Content>(_ request: IETF.RFC.`9110`.Message.Request<Content>) {
            do throws(HTTP.Router.Error) {
                self = try HTTP.route(Self.self, HTTP.Router.Request(method: request.method, target: request.target))
            } catch {
                return nil
            }
        }

        public var printed: Swift.String {
            get throws(HTTP.Router.Error) {
                try HTTP.target(Self.self, for: self).reference ?? Census.Pages.root
            }
        }
    }

    extension Census.Pages {
        public static func placed(_ repository: Census.Repository.ID, in pages: Census.Pages) async throws(Census.Absence) -> Census.Placement? {
            do throws(Census.Absence) {
                return try await pages.placement(owner: nil, repository: repository).first
            } catch .notFound {
                return nil
            }
        }
    }
#endif
