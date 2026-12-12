#if Refresh
    public import Byte
    import Cardinal
    public import Census
    import Census_Inventory
    public import IETF_RFC_9110
    import JSON

    extension Census.Refresh.Hook {
        public static let readings = "/hooks/census"

        public static let reading = IETF.RFC.`9110`.MediaType("application", "vnd.census.reading+json")

        public static let sweeps = "/hooks/census/sweeps"

        public static let sweep = IETF.RFC.`9110`.MediaType("application", "vnd.census.sweep+json")

        public static let plans = "/hooks/census/sweeps/plans"

        public static let plan = IETF.RFC.`9110`.MediaType("application", "vnd.census.plan+json")

        public static let harnesses = "/hooks/census/harness"

        public static let harness = IETF.RFC.`9110`.MediaType("application", "vnd.census.harness+json")

        public static let placements = "/hooks/census/placement"

        public static let placement = IETF.RFC.`9110`.MediaType("application", "vnd.census.placement+json")

        public static let interfaces = "/hooks/census/interface"

        public static let interface = IETF.RFC.`9110`.MediaType("application", "vnd.census.interface+json")

        public static let coverages = "/hooks/census/coverage"

        public static let coverage = IETF.RFC.`9110`.MediaType("application", "vnd.census.coverage+json")

        public static let conformances = "/hooks/census/conformances"

        public static let conformance = IETF.RFC.`9110`.MediaType("application", "vnd.census.conformances+json")

        public static let unused = "/hooks/census/unused"

        public static let usage = IETF.RFC.`9110`.MediaType("application", "vnd.census.unused+json")

        public static func limit(_ type: IETF.RFC.`9110`.MediaType?) -> Swift.Int? {
            if type?.type == reading.type && type?.subtype == reading.subtype { return 32 << 20 }
            if type?.type == sweep.type && type?.subtype == sweep.subtype { return 32 << 20 }
            if type?.type == interface.type && type?.subtype == interface.subtype { return 32 << 20 }
            if type?.type == coverage.type && type?.subtype == coverage.subtype { return 32 << 20 }
            if type?.type == conformance.type && type?.subtype == conformance.subtype { return 32 << 20 }
            if type?.type == usage.type && type?.subtype == usage.subtype { return 32 << 20 }
            if type?.type == plan.type && type?.subtype == plan.subtype { return 8 << 20 }
            if type?.type == harness.type && type?.subtype == harness.subtype { return 8 << 20 }
            if type?.type == placement.type && type?.subtype == placement.subtype { return 8 << 20 }
            return nil
        }

        public static func serves(_ path: Swift.String) -> Swift.Bool {
            path == readings || path == sweeps || path == plans || path == harnesses || path == placements || path == interfaces
                || path == coverages || path == conformances || path == unused
        }
    }

    extension Census.Refresh {
        public typealias Request = IETF.RFC.`9110`.Message.Request<[Byte]>
        public typealias Answer = IETF.RFC.`9110`.Message.Response<[Byte]>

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
                let signature = request.headers[IETF.RFC.`9110`.Field.Name(unchecked: Hook.signature)].first?.text ?? ""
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

                case Hook.plans:
                    let plan = try await self.planned(body)
                    onIngested?()
                    return Self.json(
                        .created,
                        .object([
                            ("parts", .number(plan.parts.count)),
                            ("repositories", .number(plan.parts.flatMap(\.repositories).count)),
                        ])
                    )

                case Hook.harnesses:
                    let written = try await self.harnessed(body)
                    return Self.json(.created, .object([("results", .number(Swift.Int(clamping: written)))]))

                case Hook.interfaces:
                    let written = try await self.interfaced(body)
                    return Self.json(.created, .object([("symbols", .number(Swift.Int(clamping: written)))]))

                case Hook.coverages:
                    let written = try await self.covered(body)
                    return Self.json(.created, .object([("functions", .number(Swift.Int(clamping: written)))]))

                case Hook.conformances:
                    let written = try await self.conformed(body)
                    return Self.json(.created, .object([("answers", .number(Swift.Int(clamping: written)))]))

                case Hook.unused:
                    let written = try await self.unused(body)
                    return Self.json(.created, .object([("symbols", .number(Swift.Int(clamping: written)))]))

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
