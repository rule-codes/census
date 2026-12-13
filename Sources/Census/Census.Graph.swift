import Cardinal
public import Tagged

extension Census {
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
    public func findings(of rule: Census.Rule) -> [Census.Finding] { Self.findings(self, of: rule) }

    static func findings(_ graph: Self, of rule: Census.Rule) -> [Census.Finding] {
        switch rule {
        case .packageCycle: graph.cycles

        case .kindPackage:
            graph.kinds.filter { $0.round != nil }.map { .init(rule: .kindPackage, package: $0.package, detail: $0.parent.underlying) }

        default: []
        }
    }
}

extension Census.Graph {
    public var cycles: [Census.Finding] { .init(cycles: self) }
}

extension Census.Graph {
    public var kinds: [Census.Kind] { .init(kinds: self) }
}

extension Census.Graph {
    public var depths: [Census.Package.ID: Int] { .init(depths: self) }
}

extension Array where Element == Census.Finding {
    init(cycles graph: Census.Graph) {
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
        self = findings
    }
}

extension Array where Element == Census.Kind {
    init(kinds graph: Census.Graph) {
        var package: [Census.Revision.ID: Census.Package.ID] = [:]
        var atom: [Census.Revision.ID: Bool] = [:]
        for node in graph.nodes {
            package[node.revision] = package[node.revision] ?? node.package
            atom[node.revision] = atom[node.revision] ?? (node.class == .atom)
        }
        func bytes(_ revision: Census.Revision.ID) -> String.UTF8View { (package[revision]?.underlying ?? "").utf8 }
        let ordered = Set(graph.candidates)
            .filter { package[$0.kind] != nil && package[$0.parent] != nil && $0.kind != $0.parent }
            .sorted {
                $0.kind == $1.kind
                    ? bytes($0.parent).lexicographicallyPrecedes(bytes($1.parent))
                    : bytes($0.kind).lexicographicallyPrecedes(bytes($1.kind))
            }
        var out: [Census.Revision.ID: Set<Census.Revision.ID>] = [:]
        for edge in graph.edges where edge.source != edge.target { out[edge.source, default: []].insert(edge.target) }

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
                    } else if atom[parent] == true, others.contains(where: { atom[$0] != true }) {
                        .class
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
        self = ordered.compactMap { candidate in
            guard let standing = standings[candidate], let kind = package[candidate.kind], let parent = package[candidate.parent]
            else { return nil }
            if folded[candidate.kind] != nil, rounds[candidate] == nil { return nil }
            return Census.Kind(package: kind, parent: parent, standing: standing, round: rounds[candidate])
        }
    }
}

extension Dictionary where Key == Census.Package.ID, Value == Int {
    init(depths graph: Census.Graph) {
        var package: [Census.Revision.ID: Census.Package.ID] = [:]
        for node in graph.nodes { package[node.revision] = package[node.revision] ?? node.package }
        var out: [Census.Revision.ID: Set<Census.Revision.ID>] = [:]
        for edge in graph.edges where edge.source != edge.target && package[edge.source] != nil && package[edge.target] != nil {
            out[edge.source, default: []].insert(edge.target)
        }
        var index: [Census.Revision.ID: Int] = [:]
        var low: [Census.Revision.ID: Int] = [:]
        var stack: [Census.Revision.ID] = []
        var onStack: Set<Census.Revision.ID> = []
        var depth: [Census.Revision.ID: Int] = [:]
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
                    frames[frames.index(before: frames.endIndex)].position += 1
                    let successor = frame.successors[frame.position]
                    if index[successor] == nil {
                        open(successor)
                    } else if onStack.contains(successor) {
                        low[frame.node] = Swift.min(low[frame.node, default: 0], index[successor, default: 0])
                    }
                    continue
                }
                frames.removeLast()
                if let parent = frames.last { low[parent.node] = Swift.min(low[parent.node, default: 0], low[frame.node, default: 0]) }
                guard low[frame.node] == index[frame.node] else { continue }
                var component: [Census.Revision.ID] = []
                while let member = stack.popLast() {
                    onStack.remove(member)
                    component.append(member)
                    if member == frame.node { break }
                }
                let members = Set(component)
                let below = component.flatMap { out[$0] ?? [] }.filter { !members.contains($0) }.compactMap { depth[$0] }
                let stands = below.max().map { $0 + 1 } ?? 0
                for member in component { depth[member] = stands }
            }
        }
        for revision in package.keys.sorted(by: { $0.underlying < $1.underlying }) where index[revision] == nil {
            visit(revision)
        }
        var depths: [Census.Package.ID: Int] = [:]
        for (revision, stands) in depth {
            if let id = package[revision] { depths[id] = Swift.max(depths[id] ?? 0, stands) }
        }
        self = depths
    }
}
