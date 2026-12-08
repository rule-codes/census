import Cardinal
public import Git
public import Tagged
import Time

extension Census {
    /// Whether a repository is ready for its tag at one head: every lint tool measured that head and found no error or warning there, every platform
    /// check of that head is green or excepted, `validate` is green and `allocations` green or excepted. What is
    /// missing names each gate that does not hold, such as `macos: red` or `windows: no check`.
    public struct Readiness: Hashable, Sendable {
        public let repository: Census.Repository.ID
        /// The head every gate is asked at: the head the census read last; none when it holds none.
        public let head: Git.Object.ID?
        public let missing: [String]

        public init(repository: Census.Repository.ID, head: Git.Object.ID?, missing: [String]) {
            self.repository = repository
            self.head = head
            self.missing = missing
        }

        /// Whether every gate holds.
        public var isReady: Bool { head != nil && missing.isEmpty }
    }
}

extension Census.Readiness {
    /// The readiness of `repository` at `head`, from the checks and lint counts made of that head alone.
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
        // WHY: a tool that did not measure the head says nothing of its findings, so the lint is 0 only when all did.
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
            // WHY: a verdict of the head says more than a sweep that did not build or run it.
            if let held = states[check.kind], held.isVerdict, !check.state.isVerdict { continue }
            states[check.kind] = check.state
        }
        // WHY: a hop count measures a package and holds nothing back, so it is no gate.
        for kind in Census.Check.Kind.allCases where kind != .hops {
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
