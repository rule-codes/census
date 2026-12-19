import Package
import Tagged

extension Array where Element == Census.Finding {
    public init(lowering nestings: [Census.Nesting], in graph: Census.Graph) {
        var package: [Census.Revision.ID: Census.Package.ID] = [:]
        for node in graph.nodes { package[node.revision] = package[node.revision] ?? node.package }
        var out: [Census.Revision.ID: Set<Census.Revision.ID>] = [:]
        for edge in graph.edges where edge.source != edge.target && package[edge.source] != nil && package[edge.target] != nil {
            out[edge.source, default: []].insert(edge.target)
        }
        var reach: [Census.Revision.ID: Set<Census.Revision.ID>] = [:]
        func reached(from start: Census.Revision.ID) -> Set<Census.Revision.ID> {
            if let known = reach[start] { return known }
            var seen: Set<Census.Revision.ID> = []
            var pending = [Census.Revision.ID](out[start] ?? [])
            while let next = pending.popLast() {
                guard seen.insert(next).inserted else { continue }
                pending += out[next] ?? []
            }
            reach[start] = seen
            return seen
        }
        let kinds = Set(graph.candidates)
        var findings: [Census.Finding] = []
        for nesting in Set(nestings) {
            let (user, holder) = (nesting.revision, nesting.holder)
            guard let held = package[holder], let using = package[user] else { continue }
            guard !Self.named(using).hasPrefix(Self.named(held) + "-") else { continue }
            if let last = nesting.path.components.last,
                Package::Package.Concept(type: [last]) == Package::Package.Concept(Census.Repository.ID(using.underlying))
            {
                continue
            }
            guard reached(from: user).contains(holder), !reached(from: holder).contains(user) else { continue }
            guard !kinds.contains(.init(kind: user, parent: holder)) else { continue }
            let others = (out[user] ?? []).subtracting([holder])
            guard !others.contains(where: { reached(from: $0).contains(holder) }) else { continue }
            findings.append(.init(rule: .lowerNamespace, package: nesting.package, detail: "\(nesting.path) belongs in \(held.underlying)"))
        }
        self = findings
    }

    private static func named(_ package: Census.Package.ID) -> Swift.String {
        package.underlying.split(separator: "/").dropFirst().first.map(Swift.String.init) ?? ""
    }
}
