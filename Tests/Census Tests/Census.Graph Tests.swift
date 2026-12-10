import Census
import Tagged
import Testing

@Suite struct `Census.Graph Tests` {
    @Test func `a package is one deeper than its deepest dependency, and a cycle is one depth`() {
        let packages: [Census.Package.ID] = ["invented/base", "invented/left", "invented/right", "invented/top"]
        let nodes = packages.enumerated().map { Census.Node(revision: .init($0.offset), package: $0.element, class: .atom) }
        let edges: [Census.Edge] = [
            .init(source: 1, target: 0),
            .init(source: 1, target: 2),
            .init(source: 2, target: 1),
            .init(source: 3, target: 2),
        ]
        let depths = Census.Graph(nodes: nodes, edges: edges, candidates: []).depths
        #expect(depths == ["invented/base": 0, "invented/left": 1, "invented/right": 1, "invented/top": 2])
    }

    @Test func `packages that take each other behind traits share one depth, and are on a package cycle`() {
        let packages: [Census.Package.ID] = ["invented/base", "invented/left", "invented/right", "invented/top"]
        let nodes = packages.enumerated().map { Census.Node(revision: .init($0.offset), package: $0.element, class: .atom) }
        let edges: [Census.Edge] = [
            .init(source: 1, target: 0),
            .init(source: 1, target: 2, gated: true),
            .init(source: 2, target: 1, gated: true),
            .init(source: 3, target: 2),
        ]
        let graph = Census.Graph(nodes: nodes, edges: edges, candidates: [])
        #expect(graph.depths == ["invented/base": 0, "invented/left": 1, "invented/right": 1, "invented/top": 2])
        #expect(Set(graph.cycles.map(\.package)) == ["invented/left", "invented/right"])
    }

    @Test func `a package that depends on no package of the fleet is at depth 0`() {
        let nodes = [Census.Node(revision: 0, package: "invented/alone", class: .composition)]
        #expect(Census.Graph(nodes: nodes, edges: [], candidates: []).depths == ["invented/alone": 0])
    }
}
