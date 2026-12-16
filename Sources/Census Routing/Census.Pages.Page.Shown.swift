#if IETF_RFC_9110
    public import Census
    public import GitHub
    import Tagged

    extension Census.Pages.Page {
        public struct Shown: Swift.Hashable, Swift.Sendable {
            public let organization: GitHub.Owner.Login?
            public let platform: Census.Catalogue.Platform?
            public let order: Census.Catalogue.Order?

            public init(
                organization: GitHub.Owner.Login? = nil,
                platform: Census.Catalogue.Platform? = nil,
                order: Census.Catalogue.Order? = nil
            ) {
                self.organization = organization
                self.platform = platform
                self.order = order
            }
        }
    }
#endif
