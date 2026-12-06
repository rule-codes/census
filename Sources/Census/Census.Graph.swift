import Cardinal
public import Tagged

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

        var standings: [Census.Candidate: Census.Kind.Standing] = [:]
        var rounds: [Census.Candidate: Cardinal] = [:]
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

extension Census.Graph {
    /// How high each node's package stands: 0 for one that takes no other node, and otherwise one more than the
    /// highest it takes. Packages on one cycle stand as high as each other, at one more than the highest they take
    /// outside it.
    public var heights: [Census.Package.ID: Int] {
        var package: [Census.Revision.ID: Census.Package.ID] = [:]
        for node in nodes { package[node.revision] = package[node.revision] ?? node.package }
        var out: [Census.Revision.ID: Set<Census.Revision.ID>] = [:]
        for edge in edges where edge.source != edge.target && package[edge.source] != nil && package[edge.target] != nil {
            out[edge.source, default: []].insert(edge.target)
        }
        // Tarjan's components, each found after every component it reaches, so a component's height is known from
        // the heights before it.
        var index: [Census.Revision.ID: Int] = [:]
        var low: [Census.Revision.ID: Int] = [:]
        var stack: [Census.Revision.ID] = []
        var onStack: Set<Census.Revision.ID> = []
        var height: [Census.Revision.ID: Int] = [:]
        var next = 0
        func visit(_ start: Census.Revision.ID) {
            var frames: [(node: Census.Revision.ID, successors: [Census.Revision.ID], position: Int)] = []
            func open(_ node: Census.Revision.ID) {
                index[node] = next
                low[node] = next
                next += 1
                stack.append(node)
                onStack.insert(node)
                frames.append((node, (out[node] ?? []).sorted { $0.underlying < $1.underlying }, 0))
            }
            open(start)
            while let frame = frames.last {
                if frame.position < frame.successors.count {
                    frames[frames.count - 1].position += 1
                    let successor = frame.successors[frame.position]
                    if index[successor] == nil {
                        open(successor)
                    } else if onStack.contains(successor) {
                        low[frame.node] = min(low[frame.node]!, index[successor]!)
                    }
                    continue
                }
                frames.removeLast()
                if let parent = frames.last { low[parent.node] = min(low[parent.node]!, low[frame.node]!) }
                guard low[frame.node] == index[frame.node] else { continue }
                var component: [Census.Revision.ID] = []
                while let member = stack.popLast() {
                    onStack.remove(member)
                    component.append(member)
                    if member == frame.node { break }
                }
                let members = Set(component)
                let below = component.flatMap { out[$0] ?? [] }.filter { !members.contains($0) }.compactMap { height[$0] }
                let stands = below.isEmpty ? 0 : below.max()! + 1
                for member in component { height[member] = stands }
            }
        }
        for revision in package.keys.sorted(by: { $0.underlying < $1.underlying }) where index[revision] == nil {
            visit(revision)
        }
        var heights: [Census.Package.ID: Int] = [:]
        for (revision, stands) in height {
            if let id = package[revision] { heights[id] = max(heights[id] ?? 0, stands) }
        }
        return heights
    }
}
