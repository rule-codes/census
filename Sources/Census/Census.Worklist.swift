import Tagged

extension Census {
    /// What there is to do in a fleet: a view over a run's findings, package by package. Nothing in it is found a
    /// second time: each item is a finding with what is done about its rule.
    public struct Worklist: Hashable, Sendable {
        public let items: [Item]

        public init(items: [Item]) {
            self.items = items
        }
    }
}

extension Census.Worklist {
    /// The work list `findings` make: an item for each, by package, then by rule in the order the rules are
    /// declared, then by detail. Text is compared by its UTF-8 bytes, as ``Census/Rule/ordered(_:)`` does.
    public init(_ findings: [Census.Finding]) {
        let place = Dictionary(uniqueKeysWithValues: Census.Rule.allCases.enumerated().map { ($1, $0) })
        func precedes(_ first: String, _ second: String) -> Bool {
            first.utf8.lexicographicallyPrecedes(second.utf8)
        }
        let sorted = findings.sorted { first, second in
            if first.package != second.package { return precedes(first.package.underlying, second.package.underlying) }
            if first.rule != second.rule { return (place[first.rule] ?? 0) < (place[second.rule] ?? 0) }
            return precedes(first.detail, second.detail)
        }
        self.init(items: sorted.map(Item.init))
    }

}
