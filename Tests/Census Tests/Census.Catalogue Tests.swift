import Census
import Git
import Tagged
import Testing
import Time

@Suite struct `Census.Catalogue Tests` {
    static let catalogue: Census.Catalogue = {
        let nodes: [Census.Node] = [
            .init(revision: 0, package: "invented/server", class: .composition),
            .init(revision: 1, package: "invented/buffer", class: .atom),
            .init(revision: 2, package: "invented/rfc-1", class: .standard),
            .init(revision: 3, package: "invented/array", class: .atom),
            .init(revision: 4, package: "invented/glue", class: .composition),
        ]
        let edges: [Census.Edge] = [
            .init(source: 0, target: 2), .init(source: 0, target: 1), .init(source: 2, target: 1),
            .init(source: 1, target: 1), .init(source: 4, target: 0, gated: true),
        ]
        return Census.Catalogue(
            .init(nodes: nodes, edges: edges, candidates: []),
            products: ["invented/server": ["Server", "Client"]],
            descriptions: ["invented/server": "An invented server."],
            platforms: ["invented/server": ["apple", "linux"], "invented/glue": ["apple"]],
            embeddedTargets: ["invented/rfc-1": "RFC1"]
        )
    }()

    @Test func `the entries stand by class, then by name, each with its depth over every edge, gated or not`() {
        #expect(Self.catalogue.entries.map(\.name) == ["array", "buffer", "rfc-1", "glue", "server"])
        #expect(Self.catalogue.entries.map(\.depth) == [0, 0, 1, 3, 2])
    }

    @Test func `an entry names what it takes with no trait condition, what takes it so and its products, each in order`() {
        #expect(Self.catalogue.entry(of: "invented/glue")?.takes == [])
        #expect(Self.catalogue.entry(of: "invented/server")?.taken == [])
        let server = Self.catalogue.entry(of: "Invented/Server")
        #expect(server?.takes == ["invented/buffer", "invented/rfc-1"])
        #expect(server?.products == ["Client", "Server"])
        #expect(
            Self.catalogue.entry(of: "invented/buffer")?.taken == ["invented/rfc-1", "invented/server"]
        )
        #expect(Self.catalogue.entry(of: "invented/buffer")?.takes == [])
    }

    @Test func `a class and a name each keep what they hold`() {
        #expect(Self.catalogue.filtered(class: .atom).entries.map(\.name) == ["array", "buffer"])
        #expect(Self.catalogue.filtered(name: "RFC").entries.map(\.name) == ["rfc-1"])
        #expect(Self.catalogue.filtered(name: "invented").entries.map(\.name) == ["server"])
        #expect(Self.catalogue.filtered(name: "Client").entries.map(\.name) == ["server"])
        #expect(Self.catalogue.filtered(class: .standard, name: "buffer").entries.isEmpty)
    }

    @Test func `a platform filter keeps only entries targeting that platform`() {
        #expect(Self.catalogue.filtered(platform: .apple).entries.map(\.name) == ["array", "buffer", "rfc-1", "glue", "server"])
        #expect(Self.catalogue.filtered(platform: .linux).entries.map(\.name) == ["array", "buffer", "rfc-1", "server"])
        #expect(Self.catalogue.filtered(platform: .windows).entries.map(\.name) == ["array", "buffer", "rfc-1"])
        #expect(Self.catalogue.filtered(platform: .embedded).entries.map(\.name) == ["array", "buffer", "rfc-1"])
        #expect(Self.catalogue.filtered(class: .standard, platform: .embedded).entries.map(\.name) == ["rfc-1"])
    }

    @Test func `entries of a class can be ordered by usage, depth or products`() {
        #expect(Self.catalogue.entries(of: .atom, orderedBy: .name).map(\.name) == ["array", "buffer"])
        #expect(Self.catalogue.entries(of: .atom, orderedBy: .used).map(\.name) == ["buffer", "array"])
        #expect(Self.catalogue.entries(of: .composition, orderedBy: .depth).map(\.name) == ["server", "glue"])
        #expect(Self.catalogue.entries(of: .composition, orderedBy: .products).map(\.name) == ["server", "glue"])
    }

    @Test func `a hidden repository is no entry and in no entry's lists`() {
        let shown = Self.catalogue.without { $0 == "invented/buffer" }
        #expect(shown.entries.map(\.name) == ["array", "rfc-1", "glue", "server"])
        #expect(shown.entry(of: "invented/server")?.takes == ["invented/rfc-1"])
    }

    @Test func `an entry keeps its description, also when another repository is hidden, and has none when none is stated`() {
        #expect(Self.catalogue.entry(of: "invented/server")?.description == "An invented server.")
        #expect(Self.catalogue.without { $0 == "invented/buffer" }.entry(of: "invented/server")?.description == "An invented server.")
        #expect(Self.catalogue.filtered(name: "server").entries.first?.description == "An invented server.")
        #expect(Self.catalogue.entry(of: "invented/buffer")?.description == nil)
    }

    @Test func `a status counts each kind's latest checks`() {
        func check(
            _ repository: Census.Repository.ID,
            _ kind: Census.Check.Kind,
            _ state: Census.Check.State
        ) -> Census.Check {
            .init(
                repository: repository,
                head: Git.Object.ID(rawValue: Swift.String(repeating: "a", count: 40))!,
                kind: kind,
                state: state,
                since: .init(secondsSinceUnixEpoch: 0),
                detail: "",
                run: "",
                at: .init(secondsSinceUnixEpoch: 0)
            )
        }
        let status = Census.Status(
            packages: 2,
            checks: [
                check("invented/a", .linux, .green), check("invented/b", .linux, .red),
                check("invented/a", .windows, .notbuilt),
            ],
            work: 3
        )
        #expect(
            status.platforms == [
                .init(kind: .linux, green: 1, red: 1, excepted: 0, unchecked: 0),
                .init(kind: .windows, green: 0, red: 0, excepted: 0, unchecked: 1),
            ]
        )
    }
}
