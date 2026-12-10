#if Refresh
    public import Census
    public import GitHub
    import JSON
    import IETF_RFC_2104

    extension Census.Refresh {
        /// A push GitHub tells of with an organization webhook: the event is signed with the webhook's secret in
        /// `X-Hub-Signature-256` as `sha256=<hex>`, and names the repository pushed. A push to a branch other than the
        /// repository's default branch, or to a private repository, names nothing to read.
        public enum Hook {}
    }

    extension Census.Refresh.Hook {
        /// The header GitHub signs an event in, and the one that names the event.
        public static let signature = GitHub.Webhook.signatureHeader
        public static let event = GitHub.Webhook.eventHeader

        /// Whether `signature` is the HMAC-SHA-256 of `body` with `secret`.
        public static func verifies(_ signature: Swift.String, body: [Swift.UInt8], secret: Swift.String) -> Swift.Bool {
            let expected = IETF.RFC.`2104`.HMAC(.sha256).code(for: body, key: Swift.Array(secret.utf8))
            return GitHub.Webhook.verify(signature: signature, expected: expected)
        }

        /// `sha256=<hex>`: the HMAC-SHA-256 of `body` with `secret`, as `X-Hub-Signature-256` carries it.
        public static func signature(of body: [Swift.UInt8], secret: Swift.String) -> Swift.String {
            let digits = Swift.Array("0123456789abcdef".utf8)
            let code = IETF.RFC.`2104`.HMAC(.sha256).code(for: body, key: Swift.Array(secret.utf8))
            return "sha256=" + Swift.String(decoding: code.flatMap { [digits[Swift.Int($0 >> 4)], digits[Swift.Int($0 & 0x0F)]] }, as: Swift.UTF8.self)
        }

        /// The public repository a push event's `body` names, when the push went to its default branch.
        public static func pushed(_ body: [Swift.UInt8]) -> GitHub.Repository.Slug? {
            let json: JSON
            do throws(JSON.Error) {
                json = try JSON.parse(Swift.String(decoding: body, as: Swift.UTF8.self))
            } catch {
                return nil
            }
            let repository = json["repository"]
            let branch = Swift.String(repository["default_branch"])
            guard Swift.Bool(repository["private"]) == false, !branch.isEmpty, Swift.String(json["ref"]) == "refs/heads/\(branch)" else { return nil }
            return GitHub.Repository.Slug(Swift.String(repository["full_name"]))
        }
    }
#endif
