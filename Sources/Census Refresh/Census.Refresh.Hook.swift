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
        public static let signature = "X-Hub-Signature-256"
        public static let event = "X-GitHub-Event"

        /// Whether `signature` is the HMAC-SHA-256 of `body` with `secret`.
        public static func verifies(_ signature: Swift.String, body: [Swift.UInt8], secret: Swift.String) -> Swift.Bool {
            guard signature.hasPrefix("sha256="), let code = Self.bytes(hex: Swift.String(signature.dropFirst("sha256=".count))), code.count == 32 else {
                return false
            }
            return IETF.RFC.`2104`.HMAC(.sha256).verify(code, for: body, key: Swift.Array(secret.utf8))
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

        /// `text` as bytes, two hexadecimal digits each; nil when it is not.
        static func bytes(hex text: Swift.String) -> [Swift.UInt8]? {
            let digits = Swift.Array(text.utf8)
            guard digits.count % 2 == 0 else { return nil }
            var bytes: [Swift.UInt8] = []
            var index = 0
            while index < digits.count {
                guard let high = value(digits[index]), let low = value(digits[index + 1]) else { return nil }
                bytes.append(high << 4 | low)
                index += 2
            }
            return bytes
        }

        static func value(_ digit: Swift.UInt8) -> Swift.UInt8? {
            switch digit {
            case 48...57: digit - 48
            case 97...102: digit - 87
            case 65...70: digit - 55
            default: nil
            }
        }
    }
#endif
