#if Refresh
    import Byte
    public import Cardinal
    public import Census
    import Census_Inventory
    import Census_Store
    public import GitHub
    import GitHub_HTTP_Client
    public import HTTP
    public import HTTP_Client
    import HTTP_Router_Interface
    import IETF_RFC_3986
    import IETF_RFC_9110
    import Tagged

    extension Census.Refresh {
        public struct Source: Swift.Sendable {
            public let control: GitHub.Owner.Login
            public let owners: [GitHub.Owner.Login]
            public let http: HTTP.Client
            public let token: Swift.String
            public let hidden: Swift.Set<Census.Repository.ID>
            public let workflow: Swift.String

            public init(
                control: GitHub.Owner.Login,
                owners: [GitHub.Owner.Login] = Self.fleet,
                http: HTTP.Client,
                token: Swift.String,
                hidden: Swift.Set<Census.Repository.ID>,
                workflow: Swift.String = "census.yml"
            ) {
                self.control = control
                self.owners = ([control] + owners).reduce(into: []) { owners, owner in
                    if !owners.contains(where: { $0.underlying.lowercased() == owner.underlying.lowercased() }) { owners.append(owner) }
                }
                self.http = http
                self.token = token
                self.hidden = hidden
                self.workflow = workflow
            }
        }
    }

    extension Census.Refresh.Source {
        public static var fleet: [GitHub.Owner.Login] { ["rule-codes", "rule-interfaces", "rule-works"] }

        var workflows: GitHub.Repository.Slug { .init(workflows: self) }

        func api(_ failure: (Swift.String) -> Census.Refresh.Failure) throws(Census.Refresh.Failure) -> GitHub.API {
            try Self.api(self, failure)
        }

        static func api(
            _ source: Self,
            _ failure: (Swift.String) -> Census.Refresh.Failure
        ) throws(Census.Refresh.Failure) -> GitHub.API {
            do throws(IETF.RFC.`9110`.Field.Error) {
                return GitHub.API(over: try GitHub.client(token: source.token, agent: "census", version: "2022-11-28", over: source.http))
            } catch {
                throw failure("the request could not be written")
            }
        }
    }

    extension GitHub.Repository.Slug {
        init(workflows source: Census.Refresh.Source) {
            self.init(owner: source.control, name: ".github")
        }
    }
#endif
