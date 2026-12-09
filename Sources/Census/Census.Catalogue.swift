public import Tagged

extension Census {
    /// The fleet as a reader of its packages sees it: every placed library of one run, by class in the order of
    /// ``Census/Repository/Class/libraries`` and then by name.
    public struct Catalogue: Hashable, Sendable {
        public let entries: [Entry]

        public init(_ entries: [Entry]) {
            func place(_ entry: Entry) -> Int { Census.Repository.Class.libraries.firstIndex(of: entry.class) ?? .max }
            self.entries = entries.sorted { one, other in
                let (low, high) = (place(one), place(other))
                if low != high { return low < high }
                return one.name.lowercased().utf8.lexicographicallyPrecedes(other.name.lowercased().utf8)
            }
        }
    }
}

extension Census.Catalogue {
    /// The catalogue of `graph`: one entry per placed library, with its depth, the libraries its root package takes
    /// with no trait condition, those that take it so, the library products `products` holds for it, the description
    /// `descriptions` holds for it, and the platform metadata `platforms` and `embeddedTargets` hold for it.
    public init(
        _ graph: Census.Graph,
        products: [Census.Package.ID: [String]] = [:],
        descriptions: [Census.Package.ID: String] = [:],
        platforms: [Census.Package.ID: [String]] = [:],
        embeddedTargets: [Census.Package.ID: String] = [:]
    ) {
        var package: [Census.Revision.ID: Census.Package.ID] = [:]
        for node in graph.nodes { package[node.revision] = package[node.revision] ?? node.package }
        var takes: [Census.Revision.ID: Set<Census.Package.ID>] = [:]
        var taken: [Census.Revision.ID: Set<Census.Package.ID>] = [:]
        for edge in graph.edges where !edge.gated && edge.source != edge.target {
            guard let source = package[edge.source], let target = package[edge.target] else { continue }
            takes[edge.source, default: []].insert(target)
            taken[edge.target, default: []].insert(source)
        }
        func ordered(_ packages: Set<Census.Package.ID>?) -> [Census.Repository.ID] {
            (packages ?? []).map(\.underlying).sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }.map {
                Census.Repository.ID($0)
            }
        }
        let depths = graph.depths
        var seen: Set<Census.Revision.ID> = []
        self.init(
            graph.nodes.filter { seen.insert($0.revision).inserted }.map { node in
                Entry(
                    repository: Census.Repository.ID(node.package.underlying),
                    class: node.class,
                    depth: depths[node.package] ?? 0,
                    description: descriptions[node.package],
                    platforms: platforms[node.package] ?? [],
                    embeddedTarget: embeddedTargets[node.package],
                    products: (products[node.package] ?? []).sorted {
                        $0.utf8.lexicographicallyPrecedes($1.utf8)
                    },
                    takes: ordered(takes[node.revision]),
                    taken: ordered(taken[node.revision])
                )
            }
        )
    }
}

extension Census.Catalogue {
    /// The catalogue without the repositories `hidden` says to leave out: neither as an entry nor in another entry's
    /// lists.
    public func without(_ hidden: (Census.Repository.ID) -> Bool) -> Self {
        Self(
            entries.filter { !hidden($0.repository) }.map { entry in
                Entry(
                    repository: entry.repository,
                    class: entry.class,
                    depth: entry.depth,
                    description: entry.description,
                    platforms: entry.platforms,
                    embeddedTarget: entry.embeddedTarget,
                    products: entry.products,
                    takes: entry.takes.filter { !hidden($0) },
                    taken: entry.taken.filter { !hidden($0) }
                )
            }
        )
    }

    /// The entries of `class`, when one is given, targeting `platform`, when one is given, and whose name, description
    /// or products hold `name`, when one is given, compared without case.
    public func filtered(class: Census.Repository.Class? = nil, name: String? = nil, platform: Platform? = nil) -> Self {
        let asked = name.map { $0.lowercased() }.flatMap { $0.isEmpty ? nil : $0 }
        return Self(
            entries.filter { entry in
                let matchesClass = `class`.map { $0 == entry.class } ?? true
                let matchesPlatform = platform.map { entry.supports($0) } ?? true
                let matchesName =
                    asked.map { query in
                        entry.name.lowercased().contains(query)
                            || (entry.description?.lowercased().contains(query) ?? false)
                            || entry.products.contains { $0.lowercased().contains(query) }
                    } ?? true
                return matchesClass && matchesPlatform && matchesName
            }
        )
    }

    /// The entries of `stated`, ordered by `order` (with name as tie-breaker).
    public func entries(of stated: Census.Repository.Class, orderedBy order: Order = .name) -> [Entry] {
        let matching = entries.filter { $0.class == stated }
        switch order {
        case .name:
            return matching

        case .used:
            return matching.sorted {
                $0.taken.count != $1.taken.count
                    ? $0.taken.count > $1.taken.count
                    : $0.name.lowercased().utf8.lexicographicallyPrecedes($1.name.lowercased().utf8)
            }

        case .depth:
            return matching.sorted {
                $0.depth != $1.depth
                    ? $0.depth < $1.depth
                    : $0.name.lowercased().utf8.lexicographicallyPrecedes($1.name.lowercased().utf8)
            }

        case .products:
            return matching.sorted {
                $0.products.count != $1.products.count
                    ? $0.products.count > $1.products.count
                    : $0.name.lowercased().utf8.lexicographicallyPrecedes($1.name.lowercased().utf8)
            }
        }
    }

    /// The entry of `repository`, compared as GitHub compares names; none when the catalogue holds none.
    public func entry(of repository: Census.Repository.ID) -> Entry? {
        entries.first { $0.repository.underlying.lowercased() == repository.underlying.lowercased() }
    }
}
