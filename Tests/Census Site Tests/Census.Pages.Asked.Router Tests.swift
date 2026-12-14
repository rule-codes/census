#if IETF_RFC_9110
    import Byte
    import Census
    import Census_API
    import GitHub
    import HTTP
    import HTTP_Router
    import IETF_RFC_9110
    import Tagged
    import Testing

    @Suite struct `Census.Pages.Asked.Router Tests` {
        static let repository: Census.Repository.ID = "stack/buffer"

        static let calls: [Census.Pages.Call] = {
            let repository = Self.repository
            let run: Census.Run.ID = 7
            var calls: [Census.Pages.Call] = [
                .worklist(.init(run: nil, repository: nil)),
                .worklist(.init(run: run, repository: repository)),
                .findings(.init(run: nil, rule: nil)),
                .runs(.init()),
                .checks(.init(repository: nil, kind: nil, state: nil)),
                .checks(.init(repository: repository, kind: .macos, state: .red)),
                .lint(.init(repository: repository, tool: .swiftFormat)),
                .rules(.init(repository: nil, tool: .swiftLinter, rule: "compound type name")),
                .rules(.init(repository: repository, tool: nil, rule: "a+b & c=d")),
                .sweeps(.init(kind: .linux, sweep: 3)),
                .harness(.init(repository: repository, tool: "rename")),
                .traits(.init(run: run, repository: repository)),
                .burden(.init(run: nil, repository: nil)),
                .burden(.init(run: run, repository: repository)),
                .counts(.init(repository: nil)),
                .ready(.init(repository: repository)),
                .results(.init(repository: repository, kind: .macos)),
                .days(.init(repository: repository, kind: nil)),
                .entry(.init(repository: repository)),
                .status(.init()),
                .placement(.init(owner: "stack-forks", repository: nil)),
                .thinning(.init(run: run, repository: repository)),
                .shapes(.init(run: nil, repository: repository)),
                .locks(.init(run: run, repository: nil)),
                .namesakes(.init(run: run, atom: repository)),
                .settled(.init(run: nil, repository: repository)),
                .roles(.init(run: run, role: "a router of requests")),
                .symbols(.init(repository: repository)),
                .coverage(.init(repository: repository)),
                .conformances(.init(repository: repository)),
                .unused(.init(repository: repository)),
            ]
            calls += Census.Rule.allCases.map { .findings(.init(run: run, rule: $0)) }
            calls += Census.Repository.Class.libraries.map { .catalogue(.init(stated: $0, name: "Swift & C++")) }
            return calls
        }()

        static let asked: [Census.Pages.Asked] =
            calls.flatMap { call in [Census.Pages.Asked(call: call, form: .page), Census.Pages.Asked(call: call, form: .json)] }
            + Census.Catalogue.Order.allCases.flatMap { order in
                Census.Catalogue.Platform.allCases.map { platform in
                    Census.Pages.Asked(
                        call: .catalogue(.init(stated: nil, name: nil)),
                        form: .page,
                        order: order,
                        platform: platform,
                        organization: "stack-forks"
                    )
                }
            }

        @Test func `every call the router prints reads back as the same call`() throws {
            for asked in Self.asked {
                let request = try HTTP.request(Census.Pages.Asked.self, for: asked)
                #expect(try HTTP.route(Census.Pages.Asked.self, request) == asked, "\(asked)")
                let printed = try asked.printed
                #expect(Census.Pages.Asked(IETF.RFC.`9110`.Message.Request<[Byte]>(method: .get, target: .init(unchecked: printed))) == asked, "\(printed)")
            }
        }

        @Test func `the router prints the addresses the pages link to`() {
            #expect(Census.Pages.address(worklist: nil) == "/repositories")
            #expect(Census.Pages.address(worklist: Self.repository, run: 3, form: .json) == "/repositories/stack/buffer.json?run=3")
            #expect(Census.Pages.address(entry: Self.repository, form: .json) == "/packages/stack/buffer.json")
            #expect(Census.Pages.address(interface: Self.repository) == "/packages/stack/buffer/interface")
            #expect(Census.Pages.address(status: .page) == "/packages/status")
            #expect(Census.Pages.address(catalogue: nil, order: .name) == "/packages")
            #expect(Census.Pages.address(catalogue: .atom, name: "a b", order: .used) == "/packages?class=atom&name=a%20b&sort=used")
            #expect(Census.Pages.address(checks: Self.repository, kind: .macos, state: .red) == "/repositories/checks?repository=stack/buffer&kind=macos&state=red")
            #expect(Census.Pages.address(rules: nil, rule: "a+b") == "/repositories/rules?rule=a%2Bb")
        }

        @Test func `a request outside the pages asks nothing`() {
            func asked(_ address: String, method: IETF.RFC.`9110`.Method = .get) -> Census.Pages.Asked? {
                Census.Pages.Asked(IETF.RFC.`9110`.Message.Request<[Byte]>(method: method, target: .init(unchecked: address)))
            }
            #expect(asked("/repositories", method: .post) == nil)
            #expect(asked("/elsewhere") == nil)
            #expect(asked("/repositories/stack/buffer/more") == nil)
            #expect(asked("/packages/stack/buffer/other") == nil)
            #expect(asked("/repositories?run=0") == nil)
            #expect(asked("/repositories/traits") == nil)
            #expect(asked("/packages?class=control") == nil)
            #expect(asked("/repositories/runs.json")?.form == .json)
            #expect(asked("/repositories/?utm=x") == Census.Pages.Asked(call: .worklist(.init(run: nil, repository: nil)), form: .page))
        }
    }
#endif
