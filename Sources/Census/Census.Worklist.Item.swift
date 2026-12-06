public import Tagged

extension Census.Worklist {
    /// One thing to do: a finding of a rule, or a signal of the sweeps, with what is done about it.
    public struct Item: Hashable, Sendable {
        public let source: Source
        public let package: Census.Package.ID
        public let detail: String

        public init(source: Source, package: Census.Package.ID, detail: String) {
            self.source = source
            self.package = package
            self.detail = detail
        }
    }
}

extension Census.Worklist.Item {
    /// Where an item comes from: a fleet rule over a run, or what the sweeps' results say.
    public enum Source: Hashable, Sendable {
        case rule(Census.Rule)
        case signal(Census.Signal)
    }
}

extension Census.Worklist.Item.Source: CustomStringConvertible {
    /// The rule's or the signal's word.
    public var description: String {
        switch self {
        case .rule(let rule): rule.rawValue
        case .signal(let signal): signal.rawValue
        }
    }
}

extension Census.Worklist.Item {
    /// The item a finding is.
    public init(_ finding: Census.Finding) {
        self.init(source: .rule(finding.rule), package: finding.package, detail: finding.detail)
    }

    /// The item a signal is: on the repository's root package, its detail after the kind of build.
    public init(_ found: Census.Signal.Found) {
        self.init(source: .signal(found.signal), package: .init(found.repository.underlying), detail: "\(found.kind): \(found.detail)")
    }

    /// The rule of a finding; none for a signal.
    public var rule: Census.Rule? {
        if case .rule(let rule) = source { rule } else { nil }
    }

    /// The signal; none for a finding.
    public var signal: Census.Signal? {
        if case .signal(let signal) = source { signal } else { nil }
    }

    /// What is done about it.
    public var action: String {
        switch source {
        case .rule(let rule): Census.Rule.Action(rule).rawValue
        case .signal(let signal): Census.Signal.Action(signal).rawValue
        }
    }
}
