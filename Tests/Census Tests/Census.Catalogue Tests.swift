import Census
import Git
import Tagged
import Testing
import Time

@Suite struct `Census.Catalogue Tests` {
    static let catalogue: Census.Catalogue = {
        let nodes: [Census.Node] = [
            .init(revision: 0, package: "invented/server", layer: .compositions),
            .init(revision: 1, package: "invented/buffer", layer: .atoms),
            .init(revision: 2, package: "invented/rfc-1", layer: .standards),
            .init(revision: 3, package: "invented/array", layer: .molecules),
        ]
        let edges: [Census.Edge] = [
            .init(source: 0, target: 2), .init(source: 0, target: 1), .init(source: 2, target: 1),
            .init(source: 1, target: 1),
        ]
        return Census.Catalogue(
            .init(nodes: nodes, edges: edges, candidates: []),
            products: ["invented/server": ["Server", "Client"]],
            descriptions: ["invented/server": "An invented server."]
        )
    }()

    @Test func `the lowest layer comes first, then the name; atoms and molecules stand together`() {
        #expect(Self.catalogue.entries.map(\.name) == ["array", "buffer", "rfc-1", "server"])
    }

    @Test func `an entry names what it takes, what takes it and its products, each in order`() {
        let server = Self.catalogue.entry(of: "Invented/Server")
        #expect(server?.takes == ["invented/buffer", "invented/rfc-1"])
        #expect(server?.products == ["Client", "Server"])
        #expect(
            Self.catalogue.entry(of: "invented/buffer")?.taken == ["invented/rfc-1", "invented/server"]
        )
        #expect(Self.catalogue.entry(of: "invented/buffer")?.takes == [])
    }

    @Test func `a layer and a name each keep what they hold`() {
        #expect(Self.catalogue.filtered(layer: .atoms).entries.map(\.name) == ["array", "buffer"])
        #expect(Self.catalogue.filtered(name: "RFC").entries.map(\.name) == ["rfc-1"])
        #expect(Self.catalogue.filtered(layer: .standards, name: "buffer").entries.isEmpty)
    }

    @Test func `a hidden repository is no entry and in no entry's lists`() {
        let shown = Self.catalogue.without { $0 == "invented/buffer" }
        #expect(shown.entries.map(\.name) == ["array", "rfc-1", "server"])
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
