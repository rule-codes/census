import Census
import Tagged
import Testing

@Suite struct `Census.Graph Tests` {
    @Test func `a package stands one higher than the highest it takes, and a cycle stands as one`() {
        let packages: [Census.Package.ID] = ["invented/base", "invented/left", "invented/right", "invented/top"]
        let nodes = packages.enumerated().map { Census.Node(revision: .init($0.offset), package: $0.element, layer: .atoms) }
        let edges: [Census.Edge] = [
            .init(source: 1, target: 0),
            .init(source: 1, target: 2),
            .init(source: 2, target: 1),
            .init(source: 3, target: 2),
        ]
        let heights = Census.Graph(nodes: nodes, edges: edges, candidates: []).heights
        #expect(heights == ["invented/base": 0, "invented/left": 1, "invented/right": 1, "invented/top": 2])
    }
}
