public import Tagged

extension Census {
    /// What there is to do in a fleet: a view over a run's findings and the sweeps' signals, package by package,
    /// lowest package first. Nothing in it is found a second time: each item is a finding or a signal with what is
    /// done about it.
    public struct Worklist: Hashable, Sendable {
        public let items: [Item]

        public init(items: [Item]) {
            self.items = items
        }
    }
}

extension Census.Worklist {
    /// The work list `findings` and `signals` make. A repository that is not built because a dependency fails is no
    /// item of its own when that dependency is red on the same kind of build, and reds of one kind of build with the
    /// same first error are one item, on the lowest of their packages, naming the others.
    ///
    /// The items stand by package, lowest first by `heights`, then packages without a height; packages of one height
    /// by name. A package's items stand by rule in the order the rules are declared, then by signal in the order the
    /// signals are declared, then by detail. Text is compared by its UTF-8 bytes, as ``Census/Rule/ordered(_:)``
    /// does. A package without a height of its own stands at the height of its repository's root package.
    public init(
        _ findings: [Census.Finding],
        signals: [Census.Signal.Found] = [],
        heights: [Census.Package.ID: Int] = [:]
    ) {
        func precedes(_ first: String, _ second: String) -> Bool {
            first.utf8.lexicographicallyPrecedes(second.utf8)
        }
        func height(_ package: Census.Package.ID) -> Int? {
            if let height = heights[package] { return height }
            let root = package.underlying.split(separator: "/").prefix(2).joined(separator: "/")
            return heights[.init(root)]
        }
        let items = findings.map(Item.init) + Self.items(of: signals, height: height)
        let rules = Dictionary(uniqueKeysWithValues: Census.Rule.allCases.enumerated().map { ($1, $0) })
        let kinds = Dictionary(uniqueKeysWithValues: Census.Signal.allCases.enumerated().map { ($1, $0) })
        func place(_ source: Item.Source) -> Int {
            switch source {
            case .rule(let rule): rules[rule] ?? 0
            case .signal(let signal): rules.count + (kinds[signal] ?? 0)
            }
        }
        let sorted = items.sorted { first, second in
            if first.package != second.package {
                switch (height(first.package), height(second.package)) {
                case (let one?, let other?) where one != other: return one < other
                case (.some, nil): return true
                case (nil, .some): return false
                default: return precedes(first.package.underlying, second.package.underlying)
                }
            }
            if first.source != second.source { return place(first.source) < place(second.source) }
            return precedes(first.detail, second.detail)
        }
        self.init(items: sorted)
    }

    /// The items `signals` make: a repository not built for a dependency that is red on the same kind of build is
    /// left out, and reds of one kind with one detail are one item on the lowest of their packages.
    static func items(of signals: [Census.Signal.Found], height: (Census.Package.ID) -> Int?) -> [Item] {
        func name(_ repository: Census.Repository.ID) -> String {
            String(repository.underlying.split(separator: "/").last ?? "").lowercased()
        }
        var failing: Set<String> = []
        for found in signals where found.signal == .red || found.signal == .timeout {
            failing.insert("\(found.kind)\u{0}\(name(found.repository))")
        }
        let kept = signals.filter { found in
            guard found.signal == .red, found.detail.hasPrefix("it depends on ") else { return true }
            let named = found.detail.dropFirst("it depends on ".count).prefix { $0 != ":" }
            let dependency = String(named.split(separator: "/").last ?? "").lowercased()
            return !failing.contains("\(found.kind)\u{0}\(dependency)")
        }
        var groups: [String: [Census.Signal.Found]] = [:]
        var order: [String] = []
        var items: [Item] = []
        for found in kept {
            guard found.signal == .red, !found.detail.hasPrefix("it depends on ") else {
                items.append(.init(found))
                continue
            }
            let key = "\(found.kind)\u{0}\(found.detail)"
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append(found)
        }
        for key in order {
            let group = groups[key, default: []].sorted { first, second in
                let one = height(.init(first.repository.underlying)) ?? .max
                let other = height(.init(second.repository.underlying)) ?? .max
                if one != other { return one < other }
                return first.repository.underlying.utf8.lexicographicallyPrecedes(second.repository.underlying.utf8)
            }
            let lowest = group[0]
            guard group.count > 1 else {
                items.append(.init(lowest))
                continue
            }
            let others = group.dropFirst().map(\.repository.underlying).joined(separator: ", ")
            items.append(
                .init(
                    source: .signal(.red),
                    package: .init(lowest.repository.underlying),
                    detail: "\(lowest.kind): \(lowest.detail) (the same first error in \(others))"
                )
            )
        }
        return items
    }
}
