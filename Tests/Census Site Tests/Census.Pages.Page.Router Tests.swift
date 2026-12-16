#if IETF_RFC_9110
    import Byte
    import Census
    import Census_API
    import Census_Routing
    import Coder
    import GitHub
    import HTTP
    import HTTP_Router
    import IETF_RFC_9110
    import Optic
    import Tagged
    import Testing

    @Suite struct `Census.Pages.Page.Router Tests` {
        static let repository: Census.Repository.ID = "stack/buffer"

        static let pages: [Census.Pages.Page] = {
            let repository = Self.repository
            let run: Census.Run.ID = 7
            var pages: [Census.Pages.Page] = [
                .worklist(nil),
                .worklist(run),
                .repository(repository, nil),
                .repository(repository, run),
                .findings(nil, nil),
                .runs,
                .checks(nil, nil, nil),
                .checks(repository, .macos, .red),
                .lint(repository, .swiftFormat),
                .rules(nil, .swiftLinter, "compound type name"),
                .rules(repository, nil, "a+b & c=d"),
                .sweeps(.linux, 3, nil),
                .harness(repository, "rename"),
                .traits(repository, run),
                .burden(nil, nil),
                .burden(repository, run),
                .counts(nil),
                .ready(repository),
                .results(repository, .macos, nil),
                .days(repository, nil),
                .placement("stack-forks"),
                .thinning(run, repository),
                .shapes(nil, repository),
                .locks(run, nil),
                .namesakes(run, repository),
                .settled(nil, repository),
                .roles(run, "a router of requests"),
                .entry(repository),
                .status,
                .interface(repository),
                .coverage(repository),
                .conformances(repository),
                .unused(repository),
            ]
            pages += Census.Rule.allCases.map { .findings(run, $0) }
            pages += Census.Repository.Class.libraries.map { .catalogue($0, "Swift & C++", .init()) }
            pages += Census.Catalogue.Order.allCases.flatMap { order in
                Census.Catalogue.Platform.allCases.map { platform in
                    .catalogue(nil, nil, .init(organization: "stack-forks", platform: platform, order: order))
                }
            }
            return pages
        }()

        static func asked(_ address: String, method: IETF.RFC.`9110`.Method = .get) -> Census.Pages.Asked? {
            Census.Pages.Asked(IETF.RFC.`9110`.Message.Request<[Byte]>(method: method, target: .init(unchecked: address)))
        }

        @Test func `every page and every copy prints an address that reads back as itself`() throws {
            for page in Self.pages {
                let request = try HTTP.request(Census.Pages.Page.self, for: page)
                #expect(try HTTP.route(Census.Pages.Page.self, request) == page, "\(page)")
                #expect(Self.asked(page.address) == Census.Pages.Asked(page), "\(page.address)")
                let copy = Census.Pages.Asked(page).copy
                #expect(copy == page.copy)
                let asked = Census.Pages.Asked(page)
                #expect(Self.asked(copy) == Census.Pages.Asked(call: asked.call, form: .json, order: asked.order, platform: asked.platform, organization: asked.organization), "\(copy)")
            }
        }

        @Test func `the router prints the addresses the pages link to`() {
            #expect(Census.Pages.address(worklist: nil) == "/repositories")
            #expect(Census.Pages.Page.repository(Self.repository, 3).copy == "/repositories/stack/buffer.json?run=3")
            #expect(Census.Pages.Page.entry(Self.repository).copy == "/packages/stack/buffer.json")
            #expect(Census.Pages.address(interface: Self.repository) == "/packages/stack/buffer/interface")
            #expect(Census.Pages.Page.status.address == "/packages/status")
            #expect(Census.Pages.address(catalogue: nil, order: .name) == "/packages")
            #expect(Census.Pages.address(catalogue: .atom, name: "a b", order: .used) == "/packages?class=atom&name=a%20b&sort=used")
            #expect(Census.Pages.address(checks: Self.repository, kind: .macos, state: .red) == "/repositories/checks?repository=stack/buffer&kind=macos&state=red")
            #expect(Census.Pages.address(rules: nil, rule: "a+b") == "/repositories/rules?rule=a%2Bb")
        }

        @Test func `a request outside the pages asks nothing`() {
            #expect(Self.asked("/repositories", method: .post) == nil)
            #expect(Self.asked("/elsewhere") == nil)
            #expect(Self.asked("/repositories/stack/buffer/more") == nil)
            #expect(Self.asked("/packages/stack/buffer/other") == nil)
            #expect(Self.asked("/repositories/traits") == nil)
            #expect(Self.asked("/repositories/runs.json")?.form == .json)
        }

        @Test func `an empty query value is absent`() {
            #expect(Self.asked("/repositories/checks?repository=&kind=&state=") == Census.Pages.Asked(.checks(nil, nil, nil)))
            #expect(Self.asked("/repositories?run=") == Census.Pages.Asked(.worklist(nil)))
            #expect(Self.asked("/repositories/traits?repository=") == nil)
        }

        @Test func `an unknown parameter is ignored`() {
            #expect(Self.asked("/repositories/runs?utm=x") == Census.Pages.Asked(.runs))
            #expect(Self.asked("/packages/stack/buffer.json?utm=x") == Census.Pages.Asked(call: .entry(.init(repository: Self.repository)), form: .json))
        }

        @Test func `an invalid run, kind or tool refuses the route`() {
            #expect(Self.asked("/repositories?run=seven") == nil)
            #expect(Self.asked("/repositories/checks?kind=solaris") == nil)
            #expect(Self.asked("/repositories/lint?tool=hammer") == nil)
            #expect(Self.asked("/repositories/lint.json?tool=hammer") == nil)
        }

        @Test func `a number is above 0`() {
            #expect(Self.asked("/repositories?run=0") == nil)
            #expect(Self.asked("/repositories/sweeps?sweep=-1") == nil)
            #expect(Self.asked("/repositories?run=1") == Census.Pages.Asked(.worklist(1)))
        }

        @Test func `a trailing slash is accepted`() {
            #expect(Self.asked("/repositories/?utm=x") == Census.Pages.Asked(.worklist(nil)))
            #expect(Self.asked("/packages/stack/buffer/") == Census.Pages.Asked(.entry(Self.repository)))
        }

        @Test func `a rule is read by its slug`() {
            for rule in Census.Rule.allCases {
                #expect(Self.asked("/repositories/findings?rule=\(Census.Pages.slug(rule))") == Census.Pages.Asked(.findings(nil, rule)))
            }
            #expect(Self.asked("/repositories/findings?rule=no-such-rule") == nil)
        }

        @Test func `class is limited to libraries`() {
            for stated in Census.Repository.Class.allCases {
                let asked = Self.asked("/packages?class=\(stated.rawValue)")
                #expect((asked != nil) == Census.Repository.Class.libraries.contains(stated), "\(stated)")
            }
        }

        enum Host: Equatable {
            case census(Census.Pages.Asked)
            case other
        }

        struct Router: Coding {
            typealias Input = HTTP.Router.Request
            typealias Output = Host
            typealias Buffer = HTTP.Router.Request
            typealias Failure = HTTP.Router.Error

            static var census: Optic<Host, Host, Census.Pages.Asked, Census.Pages.Asked>.Prism {
                .init(
                    embed: Host.census,
                    extract: { route in
                        guard case .census(let asked) = route else { return nil }
                        return asked
                    }
                )
            }

            @HTTP.Router.Builder<Host>
            var body: some HTTP.Router.`Protocol`<Host> {
                Optic.Case.Coder(Self.census, absent: .mismatch) {
                    Census.Pages.Asked.router
                }
            }
        }

        @Test func `a host composes the pages by Census.Pages.Asked, its router and init from a request`() throws {
            var request = HTTP.Router.Request(method: .get, target: .init(unchecked: "/repositories/stack/buffer.json?run=3"))
            let route = try Router().parse(&request)
            let asked = Census.Pages.Asked(IETF.RFC.`9110`.Message.Request<[Byte]>(method: .get, target: .init(unchecked: "/repositories/stack/buffer.json?run=3")))
            #expect(route == .census(Census.Pages.Asked(call: .worklist(.init(run: 3, repository: Self.repository)), form: .json)))
            #expect(asked.map(Host.census) == route)
        }
    }
#endif
