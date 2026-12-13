import Cardinal
public import Git
public import Tagged
import Time

extension Census {
    public struct Readiness: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID?
        public let missing: [String]
        public let isReady: Bool

        public init(repository: Census.Repository.ID, head: Git.Object.ID?, missing: [String]) {
            self.repository = repository
            self.head = head
            self.missing = missing
            self.isReady = head != nil && missing.isEmpty
        }
    }
}

extension Census.Readiness {
    public init(
        repository: Census.Repository.ID,
        head: Git.Object.ID?,
        checks: [Census.Check],
        lint: [Census.Lint]
    ) {
        guard let head else {
            self.init(repository: repository, head: nil, missing: ["no head read"])
            return
        }
        var missing: [String] = []
        let measured = lint.filter { $0.head == head && $0.measured }
        for tool in Census.Lint.Tool.allCases where !measured.contains(where: { $0.tool == tool }) {
            missing.append("lint: \(tool) not measured")
        }
        let findings = measured.filter { $0.findings > 0 }
        if !findings.isEmpty {
            let total = findings.reduce(0) { $0 + Int(clamping: $1.findings) }
            let tools = findings.map { "\($0.tool) \(Int(clamping: $0.findings))" }.joined(separator: ", ")
            missing.append("lint: \(total) findings (\(tools))")
        }
        var states: [Census.Check.Kind: Census.Check.State] = [:]
        for check in checks.sorted(by: { $0.at.seconds < $1.at.seconds }) where check.head == head {
            if let held = states[check.kind], held.isVerdict, !check.state.isVerdict { continue }
            states[check.kind] = check.state
        }
        for kind in Census.Check.Kind.allCases where kind.isGate {
            let allowed: Set<Census.Check.State> = kind == .validate ? [.green] : [.green, .excepted]
            guard let state = states[kind] else {
                missing.append("\(kind): no check")
                continue
            }
            if !allowed.contains(state) { missing.append("\(kind): \(state)") }
        }
        self.init(repository: repository, head: head, missing: missing)
    }
}
