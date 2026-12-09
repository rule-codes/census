#if Refresh
    public import Byte
    import Cardinal
    public import Census
    import Census_Inventory
    public import IETF_RFC_9110
    import JSON

    extension Census.Refresh.Hook {
        /// Where census's reader asks what census holds, and posts what it read.
        public static let readings = "/hooks/census"

        /// The media type of a document the reader posts. Only a request of this type may be as large as one.
        public static let reading = IETF.RFC.`9110`.MediaType("application", "vnd.census.reading+json")

        /// Where a sweep of the fleet posts its record: each repository's state on one platform, for its commit.
        public static let sweeps = "/hooks/census/sweeps"

        /// The media type of a record a sweep posts. Only a request of this type may be as large as one.
        public static let sweep = IETF.RFC.`9110`.MediaType("application", "vnd.census.sweep+json")

        /// Where a run of the harness posts its record: what a tool's change did in each repository.
        public static let harnesses = "/hooks/census/harness"

        /// The media type of a record the harness posts.
        public static let harness = IETF.RFC.`9110`.MediaType("application", "vnd.census.harness+json")

        /// Where `census place` posts a listing of where every repository of the owners rule-codes names is held.
        public static let placements = "/hooks/census/placement"

        /// The media type of a listing `census place` writes.
        public static let placement = IETF.RFC.`9110`.MediaType("application", "vnd.census.placement+json")

        /// The most bytes a census hook request of `type` may hold: 32 MiB for a reading or a sweep record, 8 MiB for
        /// a harness record or a placement listing; nil for any other media type.
        public static func limit(_ type: IETF.RFC.`9110`.MediaType?) -> Swift.Int? {
            if type?.type == reading.type && type?.subtype == reading.subtype { return 32 << 20 }
            if type?.type == sweep.type && type?.subtype == sweep.subtype { return 32 << 20 }
            if type?.type == harness.type && type?.subtype == harness.subtype { return 8 << 20 }
            if type?.type == placement.type && type?.subtype == placement.subtype { return 8 << 20 }
            return nil
        }

        /// Whether `path` is one of the four census ingest hook paths.
        public static func serves(_ path: Swift.String) -> Swift.Bool {
            path == readings || path == sweeps || path == harnesses || path == placements
        }
    }

    extension Census.Refresh {
        public typealias Request = IETF.RFC.`9110`.Message.Request<[Byte]>
        public typealias Answer = IETF.RFC.`9110`.Message.Response<[Byte]>

        /// Answers a request to one of census's four ingest hook endpoints (`/hooks/census`, `/hooks/census/sweeps`,
        /// `/hooks/census/harness`, `/hooks/census/placement`), verifying `X-Hub-Signature-256` against `secret` on
        /// every POST and mapping failures to 400, 422 and 503 JSON responses. Returns nil for any other path.
        public func answer(
            _ request: Request,
            readers secret: Swift.String?,
            onIngested: (@Sendable () -> Void)? = nil
        ) async -> Answer? {
            let path = request.target.reference.map { Swift.String($0.prefix { $0 != "?" }) } ?? ""
            guard Hook.serves(path) else { return nil }
            do throws(Failure) {
                if path == Hook.readings, request.method == .get {
                    return Self.json(.ok, JSON(try await self.held()))
                }
                guard let secret else { return Answer(status: .notFound, headers: [], content: []) }
                guard request.method == .post else { return Answer(status: .methodNotAllowed, headers: [], content: []) }
                let body = (request.content ?? []).map(\.bitPattern)
                let signature = request.headers[IETF.RFC.`9110`.Field.Name(unchecked: Hook.signature)].first?.rawValue ?? ""
                guard Hook.verifies(signature, body: body, secret: secret) else {
                    return Answer(status: .unauthorized, headers: [], content: [])
                }
                switch path {
                case Hook.readings:
                    let ingestion = try await self.received(body)
                    onIngested?()
                    return Self.json(.created, JSON(ingestion))

                case Hook.sweeps:
                    let recorded = try await self.swept(body)
                    return Self.json(
                        .created,
                        .object([
                            ("checks", .number(Swift.Int(clamping: recorded.checks))),
                            ("lint", .number(Swift.Int(clamping: recorded.lint))),
                        ])
                    )

                case Hook.harnesses:
                    let written = try await self.harnessed(body)
                    return Self.json(.created, .object([("results", .number(Swift.Int(clamping: written)))]))

                case Hook.placements:
                    let written = try await self.placed(body)
                    return Self.json(.created, .object([("placed", .number(Swift.Int(clamping: written)))]))

                default:
                    return Answer(status: .notFound, headers: [], content: [])
                }
            } catch {
                switch error {
                case .document(let reason):
                    return Self.json(.badRequest, .object([("error", .string(reason))]))
                case .refused(let reason):
                    return Self.json(.init(422), .object([("error", .string(reason))]))
                case .listing, .start, .database:
                    return Self.json(.serviceUnavailable, .object([("error", .string("the census could not be written just now"))]))
                }
            }
        }

        static func json(_ status: IETF.RFC.`9110`.Status, _ json: JSON) -> Answer {
            Answer(
                status: status,
                headers: [IETF.RFC.`9110`.Field(name: .contentType, value: IETF.RFC.`9110`.Field.Value(unchecked: "application/json"))],
                content: [Byte](utf8: json.serialize())
            )
        }
    }
#endif
