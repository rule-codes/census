#if Refresh
    public import Census
    import HTTP
    import HTTP_Router
    public import IETF_RFC_9110
    public import Optic_Case_Macro

    extension Census.Refresh.Hook {
        @Prisms
        public enum Route: Swift.Hashable, Swift.Sendable, Swift.CaseIterable {
            case readings
            case sweeps
            case plans
            case harnesses
            case placements
            case interfaces
            case coverages
            case conformances
            case unused
        }
    }

    extension Census.Refresh.Hook.Route {
        public init?<Content>(_ request: IETF.RFC.`9110`.Message.Request<Content>) {
            self.init(target: request.target)
        }

        init?(target: HTTP.Target) {
            do throws(HTTP.Router.Error) {
                self = try HTTP.route(Self.self, HTTP.Router.Request(method: .post, target: target))
            } catch {
                return nil
            }
        }

        public var target: IETF.RFC.`9110`.Target? {
            do throws(HTTP.Router.Error) {
                return try HTTP.target(Self.self, for: self)
            } catch {
                return nil
            }
        }
    }
#endif
