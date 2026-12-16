import Cardinal
public import Git
public import Tagged
import Time

extension Census {
    public struct Candidacy: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID?
        public let stale: [Census.Check.Kind]
        public let refused: [String]

        public init(repository: Census.Repository.ID, head: Git.Object.ID?, stale: [Census.Check.Kind], refused: [String]) {
            self.repository = repository
            self.head = head
            self.stale = stale
            self.refused = refused
        }
    }
}

extension Census.Candidacy {
    public var isCandidate: Bool { Bool(candidate: self) }
}

extension Bool {
    init(candidate candidacy: Census.Candidacy) {
        self = candidacy.head != nil && candidacy.refused.isEmpty && !candidacy.stale.isEmpty
    }
}

extension Census.Candidacy {
    public init(
        repository: Census.Repository.ID,
        head: Git.Object.ID?,
        checks: [Census.Check],
        lint: [Census.Lint],
        exceptions: [Census.Exception.Held] = []
    ) {
        guard let head else {
            self.init(repository: repository, head: nil, stale: [], refused: ["no head read"])
            return
        }
        var refused: [String] = []
        let measured = lint.filter { $0.head == head && $0.measured }
        for tool in Census.Lint.Tool.allCases where !measured.contains(where: { $0.tool == tool }) {
            refused.append("lint: \(tool) not measured")
        }
        let findings = measured.filter { $0.findings > 0 }
        if !findings.isEmpty {
            let total = findings.reduce(0) { $0 + Int(clamping: $1.findings) }
            refused.append("lint: \(total) findings")
        }
        let sorted = checks.sorted { $0.at.seconds < $1.at.seconds }
        var current: [Census.Check.Kind: Census.Check.State] = [:]
        var older: [Census.Check.Kind: Census.Check] = [:]
        for check in sorted where check.state.isVerdict {
            if check.head == head { current[check.kind] = check.state } else { older[check.kind] = check }
        }
        var stale: [Census.Check.Kind] = []
        for kind in Census.Check.Kind.allCases where kind.isGate {
            if let state = current[kind] {
                if let reason = Census.Check.State.refusal(of: state, kind: kind, repository: repository, exceptions: exceptions) {
                    refused.append("\(kind): \(reason)")
                }
                continue
            }
            guard let latest = older[kind] else {
                refused.append("\(kind): no check")
                continue
            }
            if let reason = Census.Check.State.refusal(of: latest.state, kind: kind, repository: repository, exceptions: exceptions) {
                refused.append("\(kind): \(reason) at an older head")
            } else {
                stale.append(kind)
            }
        }
        self.init(repository: repository, head: head, stale: stale, refused: refused)
    }
}
