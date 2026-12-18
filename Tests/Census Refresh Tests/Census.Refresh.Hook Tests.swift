#if Refresh && Rules
    import Census
    import Census_Refresh
    import GitHub
    import HTTP
    import HTTP_Router
    import IETF_RFC_9110
    import Testing

    @Suite struct `Census.Refresh.Hook Tests` {
        static func push(ref: String = "refs/heads/main", private: Bool = false) -> [UInt8] {
            Array(#"{"ref":"\#(ref)","repository":{"full_name":"stack/buffer","private":\#(`private`),"default_branch":"main"}}"#.utf8)
        }

        @Test func `a signature is the HMAC-SHA-256 of the body with the secret`() {
            let body = Array("what do ya want for nothing?".utf8)
            let signature = "sha256=5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
            #expect(Census.Refresh.Hook.verifies(signature, body: body, secret: "Jefe"))
            #expect(!Census.Refresh.Hook.verifies(signature, body: body, secret: "jefe"))
            #expect(!Census.Refresh.Hook.verifies("sha256=00", body: body, secret: "Jefe"))
            #expect(!Census.Refresh.Hook.verifies("", body: body, secret: "Jefe"))
            #expect(Census.Refresh.Hook.signature(of: body, secret: "Jefe") == signature)
        }

        @Test func `a push to a repository's default branch names it, public or private`() {
            #expect(Census.Refresh.Hook.pushed(Self.push()) == GitHub.Repository.Slug("stack/buffer"))
            #expect(Census.Refresh.Hook.pushed(Self.push(ref: "refs/heads/other")) == nil)
            #expect(Census.Refresh.Hook.pushed(Self.push(private: true)) == GitHub.Repository.Slug("stack/buffer"))
            #expect(Census.Refresh.Hook.pushed(Array("not json".utf8)) == nil)
        }

        @Test func `every hook the router prints reads back as the same hook`() throws {
            for route in Census.Refresh.Hook.Route.allCases {
                let request = try HTTP.request(Census.Refresh.Hook.Route.self, for: route)
                #expect(try HTTP.route(Census.Refresh.Hook.Route.self, request) == route, "\(route)")
                let target = try #require(route.target, "\(route)")
                #expect(Census.Refresh.Hook.serves(target), "\(route)")
            }
            #expect(
                Census.Refresh.Hook.Route.allCases.map { $0.target?.reference } == [
                    "/hooks/census", "/hooks/census/sweeps", "/hooks/census/sweeps/plans", "/hooks/census/harness", "/hooks/census/placement",
                    "/hooks/census/interface", "/hooks/census/coverage", "/hooks/census/conformances", "/hooks/census/unused",
                ]
            )
            #expect(!Census.Refresh.Hook.serves(try HTTP.Target("/hooks/census/")))
            #expect(!Census.Refresh.Hook.serves(try HTTP.Target("/hooks/census/other")))
            #expect(!Census.Refresh.Hook.serves(try HTTP.Target("/hooks")))
        }
    }
#endif
