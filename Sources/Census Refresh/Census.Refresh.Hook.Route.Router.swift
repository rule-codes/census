#if Refresh
    public import Census
    public import Coder
    public import HTTP
    public import HTTP_Router

    extension Census.Refresh.Hook.Route {
        public struct Router: Swift.Sendable {
            public init() {}
        }
    }

    extension Census.Refresh.Hook.Route.Router: Coding {
        public typealias Input = HTTP.Router.Request
        public typealias Output = Census.Refresh.Hook.Route
        public typealias Buffer = HTTP.Router.Request
        public typealias Failure = HTTP.Router.Error

        @HTTP.Router.Builder<Census.Refresh.Hook.Route>
        public var body: some HTTP.Router.`Protocol`<Census.Refresh.Hook.Route> {
            Optic.Case.Coder(Census.Refresh.Hook.Route.prisms.readings, absent: .mismatch) {
                HTTP.Segments("hooks/census")
                HTTP.Segment.End()
            }
            Optic.Case.Coder(Census.Refresh.Hook.Route.prisms.sweeps, absent: .mismatch) {
                HTTP.Segments("hooks/census/sweeps")
                HTTP.Segment.End()
            }
            Optic.Case.Coder(Census.Refresh.Hook.Route.prisms.plans, absent: .mismatch) {
                HTTP.Segments("hooks/census/sweeps/plans")
                HTTP.Segment.End()
            }
            Optic.Case.Coder(Census.Refresh.Hook.Route.prisms.harnesses, absent: .mismatch) {
                HTTP.Segments("hooks/census/harness")
                HTTP.Segment.End()
            }
            Optic.Case.Coder(Census.Refresh.Hook.Route.prisms.placements, absent: .mismatch) {
                HTTP.Segments("hooks/census/placement")
                HTTP.Segment.End()
            }
            Optic.Case.Coder(Census.Refresh.Hook.Route.prisms.interfaces, absent: .mismatch) {
                HTTP.Segments("hooks/census/interface")
                HTTP.Segment.End()
            }
            Optic.Case.Coder(Census.Refresh.Hook.Route.prisms.coverages, absent: .mismatch) {
                HTTP.Segments("hooks/census/coverage")
                HTTP.Segment.End()
            }
            Optic.Case.Coder(Census.Refresh.Hook.Route.prisms.conformances, absent: .mismatch) {
                HTTP.Segments("hooks/census/conformances")
                HTTP.Segment.End()
            }
            Optic.Case.Coder(Census.Refresh.Hook.Route.prisms.unused, absent: .mismatch) {
                HTTP.Segments("hooks/census/unused")
                HTTP.Segment.End()
            }
        }
    }

    extension Census.Refresh.Hook.Route: HTTP.Routable {
        public static var router: Router {
            return Router()
        }
    }
#endif
