#if IETF_RFC_9110
    public import Census
    public import Coder
    public import HTTP
    public import HTTP_Router

    extension Census.Pages {
        public struct End: Swift.Sendable {
            public init() {}
        }
    }

    extension Census.Pages.End: Coding {
        public typealias Input = HTTP.Router.Request
        public typealias Output = Void
        public typealias Buffer = HTTP.Router.Request
        public typealias Failure = HTTP.Router.Error

        @HTTP.Router.Builder<Void>
        public var body: some HTTP.Router.`Protocol`<Void> {
            HTTP.Segment.End()
            Slash()
        }
    }
#endif
