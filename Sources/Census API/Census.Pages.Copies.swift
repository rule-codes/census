#if IETF_RFC_9110
    public import Census
    import Census_Routing
    public import Coder
    public import HTTP
    public import HTTP_Router
    import HTTP_Router_Interface
    public import IETF_RFC_9110

    extension Census.Pages {
        public struct Copies: Swift.Sendable {
            public init() {}
        }
    }

    extension Census.Pages.Copies: Coding {
        public typealias Input = HTTP.Router.Request
        public typealias Output = Census.Pages.Call
        public typealias Buffer = HTTP.Router.Request
        public typealias Failure = HTTP.Router.Error

        @HTTP.Router.Builder<Census.Pages.Call>
        public var body: some HTTP.Router.`Protocol`<Census.Pages.Call> {
            Self.repositories
            Self.runs
            Self.packages
        }

        @HTTP.Router.Builder<Census.Pages.Call>
        static var repositories: some HTTP.Router.`Protocol`<Census.Pages.Call> {
            Census.Pages.Worklist.router
            Census.Pages.Findings.router
            Census.Pages.Runs.router
            Census.Pages.Checks.router
            Census.Pages.Lint.router
            Census.Pages.Rules.router
            Census.Pages.Sweeps.router
            Census.Pages.Harness.router
            Census.Pages.Loosenings.router
            Census.Pages.Traits.router
            Census.Pages.Burden.router
            Census.Pages.Counts.router
            Census.Pages.Ready.router
            Census.Pages.Results.router
            Census.Pages.Days.router
            Census.Pages.Placement.router
        }

        @HTTP.Router.Builder<Census.Pages.Call>
        static var runs: some HTTP.Router.`Protocol`<Census.Pages.Call> {
            Census.Pages.Thinning.router
            Census.Pages.Shapes.router
            Census.Pages.Locks.router
            Census.Pages.Namesakes.router
            Census.Pages.Settled.router
            Census.Pages.Roles.router
        }

        @HTTP.Router.Builder<Census.Pages.Call>
        static var packages: some HTTP.Router.`Protocol`<Census.Pages.Call> {
            Census.Pages.Catalogue.router
            Census.Pages.Status.router
            Census.Pages.Entry.router
            Census.Pages.Symbols.router
            Census.Pages.Coverage.router
            Census.Pages.Conformances.router
            Census.Pages.Unused.router
        }
    }
#endif
