#if Refresh
    public import Cardinal
    public import Census
    public import GitHub
    public import IETF_RFC_9110

    extension Census.Refresh {
        public enum Hook {}
    }

    extension Census.Refresh.Hook {
        public static let signature = GitHub.Webhook.Signature.field.description
        public static let event = GitHub.Webhook.Event.field.description

        public static func verifies(_ signature: Swift.String, body: [Swift.UInt8], secret: Swift.String) -> Swift.Bool {
            GitHub.Webhook.Signature.verifies(signature, body: body, secret: secret)
        }

        public static func signature(of body: [Swift.UInt8], secret: Swift.String) -> Swift.String {
            GitHub.Webhook.Signature(of: body, secret: secret).text
        }

        public static func pushed(_ body: [Swift.UInt8]) -> GitHub.Repository.Slug? {
            guard let push = GitHub.Webhook.Push(body), !push.private, push.isDefault else { return nil }
            return push.repository
        }
    }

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

        public static func limit(_ type: IETF.RFC.`9110`.MediaType?) -> Cardinal? {
            if type?.type == reading.type && type?.subtype == reading.subtype { return Cardinal(32 << 20 as UInt) }
            if type?.type == sweep.type && type?.subtype == sweep.subtype { return Cardinal(32 << 20 as UInt) }
            if type?.type == interface.type && type?.subtype == interface.subtype { return Cardinal(32 << 20 as UInt) }
            if type?.type == coverage.type && type?.subtype == coverage.subtype { return Cardinal(32 << 20 as UInt) }
            if type?.type == conformance.type && type?.subtype == conformance.subtype { return Cardinal(32 << 20 as UInt) }
            if type?.type == usage.type && type?.subtype == usage.subtype { return Cardinal(32 << 20 as UInt) }
            if type?.type == plan.type && type?.subtype == plan.subtype { return Cardinal(8 << 20 as UInt) }
            if type?.type == harness.type && type?.subtype == harness.subtype { return Cardinal(8 << 20 as UInt) }
            if type?.type == placement.type && type?.subtype == placement.subtype { return Cardinal(8 << 20 as UInt) }
            return nil
        }

        // swift-linter:disable:next raw concept
        // REASON: the path of a request's target, a URL's path, not a file's.
        public static func serves(_ path: Swift.String) -> Swift.Bool {
            path == readings || path == sweeps || path == plans || path == harnesses || path == placements || path == interfaces
                || path == coverages || path == conformances || path == unused
        }
    }
#endif
