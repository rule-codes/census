import Cardinal
import Tagged

extension Census {
    /// The libraries of one run as a graph, from which two rules are answered by pure functions rather than by a
    /// statement. A node is a placed library's root package. An edge runs from one root package to a library it takes
    /// with no trait condition: a regular target of it, not `… Test Support`, takes a product of that library and no
    /// trait gates the dependency. A candidate is a kind with its parent, before its standing is known.
    public struct Graph: Hashable, Sendable {
        public let nodes: [Node]
        public let edges: [Edge]
        public let candidates: [Candidate]

        public init(nodes: [Node], edges: [Edge], candidates: [Candidate]) {
            self.nodes = nodes
            self.edges = edges
            self.candidates = candidates
        }
    }
}

extension Census.Graph {
    /// What the graph finds of `rule`: the packages on a cycle for `package cycle`, the kinds that fold for
    /// `kind package`, and nothing for a rule a statement answers.
    public func findings(of rule: Census.Rule) -> [Census.Finding] {
        switch rule {
        case .packageCycle: cycles

        case .kindPackage:
            kinds.filter { $0.round != nil }.map { .init(rule: .kindPackage, package: $0.package, detail: $0.parent.underlying) }

        default: []
        }
    }
}

extension Census.Graph {
    /// The `package cycle` findings: each root package that lies on a cycle of edges, with the next package on it as
    /// the detail. A package is on a cycle when a library it takes reaches it back; the next package is the first of
    /// those libraries by the bytes of its package path.
    public var cycles: [Census.Finding] {
        var package: [Census.Revision.ID: Census.Package.ID] = [:]
        for node in nodes { package[node.revision] = package[node.revision] ?? node.package }
        var out: [Census.Revision.ID: Set<Census.Revision.ID>] = [:]
        for edge in edges where edge.source != edge.target && package[edge.source] != nil && package[edge.target] != nil {
            out[edge.source, default: []].insert(edge.target)
        }
        var reach: [Census.Revision.ID: Set<Census.Revision.ID>] = [:]
        func reached(from start: Census.Revision.ID) -> Set<Census.Revision.ID> {
            if let known = reach[start] { return known }
            var seen: Set<Census.Revision.ID> = []
            var pending = Array(out[start] ?? [])
            while let next = pending.popLast() {
                guard seen.insert(next).inserted else { continue }
                pending += out[next] ?? []
            }
            reach[start] = seen
            return seen
        }
        var findings: [Census.Finding] = []
        for (source, targets) in out {
            guard let from = package[source] else { continue }
            let next =
                targets
                .filter { reached(from: $0).contains(source) }
                .compactMap { package[$0]?.underlying }
                .min { $0.utf8.lexicographicallyPrecedes($1.utf8) }
            if let next { findings.append(.init(rule: .packageCycle, package: from, detail: next)) }
        }
        return findings
    }
}

extension Census.Graph {
    /// Every kind and where it stands, by package and then by parent, in the order of their bytes.
    ///
    /// The kinds are judged in passes, each over the kinds not folded yet in the order of their package paths. A kind
    /// that folds is merged into its parent at once, so the next kind of the same pass sees the parent with the kind's
    /// edges. A kind's others are the successors of its merged node other than its parent's: it stands on `cycle` when
    /// one of them reaches the parent, else on `layer` when one is ranked above the parent, else it folds in this
    /// pass's round. Passes repeat until one folds nothing; the kinds left keep the standing of that last pass. A kind
    /// with two parents is judged against each in turn, and once it folds into one, it is listed with that one alone.
    public var kinds: [Census.Kind] {
        var package: [Census.Revision.ID: Census.Package.ID] = [:]
        var rank: [Census.Revision.ID: Int] = [:]
        for node in nodes {
            package[node.revision] = package[node.revision] ?? node.package
            rank[node.revision] = rank[node.revision] ?? node.layer.rank ?? 0
        }
        func bytes(_ revision: Census.Revision.ID) -> String.UTF8View { (package[revision]?.underlying ?? "").utf8 }
        let ordered = Set(candidates)
            .filter { package[$0.kind] != nil && package[$0.parent] != nil && $0.kind != $0.parent }
            .sorted {
                $0.kind == $1.kind
                    ? bytes($0.parent).lexicographicallyPrecedes(bytes($1.parent))
                    : bytes($0.kind).lexicographicallyPrecedes(bytes($1.kind))
            }
        var out: [Census.Revision.ID: Set<Census.Revision.ID>] = [:]
        for edge in edges where edge.source != edge.target { out[edge.source, default: []].insert(edge.target) }

        var folded: [Census.Revision.ID: Census.Revision.ID] = [:]
        var members: [Census.Revision.ID: [Census.Revision.ID]] = [:]
        func representative(_ node: Census.Revision.ID) -> Census.Revision.ID {
            var current = node
            while let next = folded[current] { current = next }
            return current
        }
        func successors(_ node: Census.Revision.ID) -> Set<Census.Revision.ID> {
            var found: Set<Census.Revision.ID> = []
            for member in members[node] ?? [node] {
                for target in out[member] ?? [] {
                    let merged = representative(target)
                    if merged != node { found.insert(merged) }
                }
            }
            return found
        }
        func reaches(_ start: Census.Revision.ID, _ goal: Census.Revision.ID) -> Bool {
            var seen: Set<Census.Revision.ID> = [start]
            var pending = [start]
            while let next = pending.popLast() {
                if next == goal { return true }
                for successor in successors(next) where seen.insert(successor).inserted { pending.append(successor) }
            }
            return false
        }

        var standings: [Census.Graph.Candidate: Census.Kind.Standing] = [:]
        var rounds: [Census.Graph.Candidate: Cardinal] = [:]
        var round: Cardinal = 0
        var folds = true
        while folds {
            folds = false
            round += 1
            for candidate in ordered where folded[candidate.kind] == nil {
                let (kind, parent) = (candidate.kind, representative(candidate.parent))
                let others = successors(kind).subtracting([parent])
                let standing: Census.Kind.Standing =
                    if parent == kind || others.contains(where: { reaches($0, parent) }) {
                        .cycle
                    } else if others.contains(where: { (rank[$0] ?? 0) > (rank[parent] ?? 0) }) {
                        .layer
                    } else {
                        .fold
                    }
                standings[candidate] = standing
                guard standing == .fold else { continue }
                folded[kind] = parent
                members[parent, default: [parent]] += members[kind] ?? [kind]
                members[kind] = nil
                rounds[candidate] = round
                folds = true
            }
        }
        return ordered.compactMap { candidate in
            guard let standing = standings[candidate], let kind = package[candidate.kind], let parent = package[candidate.parent]
            else { return nil }
            if folded[candidate.kind] != nil, rounds[candidate] == nil { return nil }
            return .init(package: kind, parent: parent, standing: standing, round: rounds[candidate])
        }
    }
}
