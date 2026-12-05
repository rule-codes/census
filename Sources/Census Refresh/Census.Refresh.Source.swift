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
    import IETF_RFC_3986
    import IETF_RFC_9110
    import Tagged

    extension Census.Refresh {
        /// Whose fleet it is, and how its reader is started.
        public struct Source: Swift.Sendable {
            /// The organization whose public repositories are the fleet.
            public let control: GitHub.Owner.Login
            /// The transport GitHub's API is asked over, and the token it is asked with.
            public let http: HTTP.Client
            public let token: Swift.String
            /// The repositories never taken.
            public let hidden: Swift.Set<Census.Repository.ID>
            /// The workflow that reads the fleet, as a file of the control organization's `.github` repository.
            public let workflow: Swift.String

            public init(
                control: GitHub.Owner.Login,
                http: HTTP.Client,
                token: Swift.String,
                hidden: Swift.Set<Census.Repository.ID>,
                workflow: Swift.String = "census.yml"
            ) {
                self.control = control
                self.http = http
                self.token = token
                self.hidden = hidden
                self.workflow = workflow
            }
        }
    }
#endif
