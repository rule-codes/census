#if IETF_RFC_9110
    public import Census
    public import Coder
    public import HTTP
    public import HTTP_Router
    import IETF_RFC_3986
    public import IETF_RFC_9110
    import Parser
    import Serializer
    import Tagged

    extension Census.Pages.Asked {
        public struct Router: Swift.Sendable {
            public init() {}
        }
    }

    extension Census.Pages.Asked.Router: Parsing, Serializing, Coding {
        public typealias Input = HTTP.Router.Request
        public typealias Output = Census.Pages.Asked
        public typealias Buffer = HTTP.Router.Request
        public typealias Failure = HTTP.Router.Error
        public typealias Body = Never

        public borrowing func parse(_ input: inout Input) throws(Failure) -> Census.Pages.Asked {
            let query = Self.query(input.target)
            var segments: [Swift.String] = []
            while let segment = Self.next(&input) {
                if !segment.isEmpty { segments.append(segment) }
            }
            var form = Census.Pages.Form.page
            if let last = segments.last, last.hasSuffix(Self.json), last.count > Self.json.count {
                segments.removeLast()
                segments.append(Swift.String(last.dropLast(Self.json.count)))
                form = .json
            }
            guard let asked = Census.Pages.Asked(segments, query: query, form: form) else { throw .mismatch }
            return asked
        }

        public func serialize(_ output: Census.Pages.Asked, into buffer: inout Buffer) throws(Failure) {
            guard let address = output.address else { throw .unprintable }
            var segments = address.segments
            if output.form == .json, let last = segments.popLast() {
                segments.append(last + Self.json)
            }
            for segment in segments {
                try HTTP.Segment.Value<Swift.String>().serialize(segment, into: &buffer)
            }
            try HTTP.Segment.End().serialize((), into: &buffer)
            guard !address.parameters.isEmpty, case .origin(let path, _) = buffer.target else { return }
            let parameters = address.parameters.map { name, value in (name, Self.encoded(value) as Swift.String?) }
            do throws(IETF.RFC.`3986`.URI.Query.Error) {
                buffer.target = .origin(path: path, query: try IETF.RFC.`3986`.URI.Query(parameters))
            } catch {
                throw .unprintable
            }
        }

        static let json = ".json"

        static let kept = IETF.RFC.`3986`.ByteSet(ascii: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~/:@")

        static func encoded(_ value: Swift.String) -> Swift.String {
            Swift.String(decoding: IETF.RFC.`3986`.percentEncode(Swift.Array(value.utf8), allowing: kept), as: Swift.UTF8.self)
        }

        static func query(_ target: HTTP.Target) -> Census.Pages.Asked.Query {
            let query: IETF.RFC.`3986`.URI.Query?
            switch target {
            case .origin(_, let asked): query = asked
            case .resource(let uri): query = uri.query
            case .authority, .asterisk: query = nil
            }
            return Census.Pages.Asked.Query(query?.description ?? "")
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

    extension Census.Pages.Asked: HTTP.Routable {
        public static var router: Router {
            Router()
        }
    }

    extension Census.Pages.Asked {
        public init?<Content>(_ request: IETF.RFC.`9110`.Message.Request<Content>) {
            guard request.method == .get || request.method == .head else { return nil }
            do throws(HTTP.Router.Error) {
                self = try HTTP.route(Self.self, HTTP.Router.Request(method: request.method, target: request.target))
            } catch {
                return nil
            }
        }

        public var printed: Swift.String {
            get throws(HTTP.Router.Error) {
                try HTTP.target(Self.self, for: self).reference ?? Census.Pages.root
            }
        }
    }
#endif
