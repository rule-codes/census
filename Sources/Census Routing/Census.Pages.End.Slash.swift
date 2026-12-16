#if IETF_RFC_9110
    public import Census
    public import Coder
    public import HTTP
    public import HTTP_Router

    extension Census.Pages.End {
        public struct Slash: Swift.Sendable {
            public init() {}
        }
    }

    extension Census.Pages.End.Slash: Coding {
        public typealias Input = HTTP.Router.Request
        public typealias Output = Void
        public typealias Buffer = HTTP.Router.Request
        public typealias Failure = HTTP.Router.Error

        @Coder.Builder<HTTP.Router.Request, HTTP.Router.Request>
        public var body: some HTTP.Router.`Protocol`<Void> {
            HTTP.Segment("")
            HTTP.Segment.End()
        }
    }
#endif
