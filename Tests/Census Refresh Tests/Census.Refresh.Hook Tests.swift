#if Refresh && Rules
    import Census
    import Census_Refresh
    import GitHub
    import Testing

    /// A push is read only when GitHub signed it with the secret, and only when it went to a public repository's
    /// default branch.
    @Suite struct `Census.Refresh.Hook Tests` {
        static func push(ref: String = "refs/heads/main", private: Bool = false) -> [UInt8] {
            Array(#"{"ref":"\#(ref)","repository":{"full_name":"rule-codes/buffer","private":\#(`private`),"default_branch":"main"}}"#.utf8)
        }

        /// RFC 4231's second test case: the key "Jefe" and the message "what do ya want for nothing?".
        @Test func `a signature is the HMAC-SHA-256 of the body with the secret`() {
            let body = Array("what do ya want for nothing?".utf8)
            let signature = "sha256=5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
            #expect(Census.Refresh.Hook.verifies(signature, body: body, secret: "Jefe"))
            #expect(!Census.Refresh.Hook.verifies(signature, body: body, secret: "jefe"))
            #expect(!Census.Refresh.Hook.verifies("sha256=00", body: body, secret: "Jefe"))
            #expect(!Census.Refresh.Hook.verifies("", body: body, secret: "Jefe"))
            #expect(Census.Refresh.Hook.signature(of: body, secret: "Jefe") == signature)
        }

        @Test func `a push to a public repository's default branch names it`() {
            #expect(Census.Refresh.Hook.pushed(Self.push()) == GitHub.Repository.Slug("rule-codes/buffer"))
            #expect(Census.Refresh.Hook.pushed(Self.push(ref: "refs/heads/other")) == nil)
            #expect(Census.Refresh.Hook.pushed(Self.push(private: true)) == nil)
            #expect(Census.Refresh.Hook.pushed(Array("not json".utf8)) == nil)
        }
    }
#endif
