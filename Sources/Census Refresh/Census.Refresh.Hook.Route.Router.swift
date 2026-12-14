#if Refresh
    public import Census
    public import Coder
    public import HTTP
    public import HTTP_Router
    import Parser
    import Serializer

    extension Census.Refresh.Hook.Route {
        public struct Router: Swift.Sendable {
            public init() {}
        }
    }

    extension Census.Refresh.Hook.Route.Router: Parsing, Serializing, Coding {
        public typealias Input = HTTP.Router.Request
        public typealias Output = Census.Refresh.Hook.Route
        public typealias Buffer = HTTP.Router.Request
        public typealias Failure = HTTP.Router.Error
        public typealias Body = Never

        public borrowing func parse(_ input: inout Input) throws(Failure) -> Census.Refresh.Hook.Route {
            var segments: [Swift.String] = []
            while let segment = Self.next(&input) {
                segments.append(segment)
            }
            guard let route = Census.Refresh.Hook.Route(segments: segments) else { throw .mismatch }
            return route
        }

        public func serialize(_ output: Census.Refresh.Hook.Route, into buffer: inout Buffer) throws(Failure) {
            for segment in output.segments {
                try HTTP.Segment.Value<Swift.String>().serialize(segment, into: &buffer)
            }
            try HTTP.Segment.End().serialize((), into: &buffer)
        }

        private static func next(_ input: inout Input) -> Swift.String? {
            var attempt = input
            do throws(Failure) {
                let segment = try HTTP.Segment.Value<Swift.String>().parse(&attempt)
                input = attempt
                return segment
            } catch {
                return nil
            }
        }
    }

    extension Census.Refresh.Hook.Route: HTTP.Routable {
        public static var router: Router {
            Router()
        }
    }
#endif
