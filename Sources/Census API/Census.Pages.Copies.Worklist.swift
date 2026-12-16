#if IETF_RFC_9110
    public import Census
    public import Coder
    public import HTTP
    public import HTTP_Router
    import Census_Routing
    import Optic

    extension Census.Pages.Copies {
        public struct Worklist: Swift.Sendable {
            public init() {}
        }
    }

    extension Census.Pages.Copies.Worklist: Coding {
        public typealias Input = HTTP.Router.Request
        public typealias Output = Census.Repository.ID?
        public typealias Buffer = HTTP.Router.Request
        public typealias Failure = HTTP.Router.Error

        @HTTP.Router.Builder<Census.Repository.ID?>
        public var body: some HTTP.Router.`Protocol`<Census.Repository.ID?> {
            Optic.Case.Coder(Census.Repository.ID?.prisms.none) {
                HTTP.Segment("repositories.json")
            }
            Optic.Case.Coder(Census.Repository.ID?.prisms.some) {
                HTTP.Segment("repositories")
                Census.Repository.Segments(ending: ".json")
            }
        }
    }
#endif
