#if Refresh
    public import Census
    import HTTP
    import HTTP_Router
    public import IETF_RFC_9110

    extension Census.Refresh.Hook {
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
        static let root = ["hooks", "census"]

        var segments: [Swift.String] {
            switch self {
            case .readings: Self.root
            case .sweeps: Self.root + ["sweeps"]
            case .plans: Self.root + ["sweeps", "plans"]
            case .harnesses: Self.root + ["harness"]
            case .placements: Self.root + ["placement"]
            case .interfaces: Self.root + ["interface"]
            case .coverages: Self.root + ["coverage"]
            case .conformances: Self.root + ["conformances"]
            case .unused: Self.root + ["unused"]
            }
        }

        init?(segments: [Swift.String]) {
            guard let route = Self.allCases.first(where: { $0.segments == segments }) else { return nil }
            self = route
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

        // swift-linter:disable:next raw concept
        // REASON: the path of a request's target, a URL's path, not a file's.
        public var path: Swift.String {
            do throws(HTTP.Router.Error) {
                return try HTTP.target(Self.self, for: self).reference ?? ""
            } catch {
                return ""
            }
        }
    }
#endif
