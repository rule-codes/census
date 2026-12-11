#if Refresh
    public import Census
    public import GitHub
    import GitHub_Webhook

    extension Census.Refresh {
        @frozen public enum Hook {}
    }

    extension Census.Refresh.Hook {
        public static let signature = GitHub.Webhook.signatureHeader
        public static let event = GitHub.Webhook.eventHeader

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
#endif
