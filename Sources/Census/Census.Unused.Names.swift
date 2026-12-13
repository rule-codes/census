extension Census.Unused {
    public struct Names: Hashable, Sendable {
        public let all: Set<String>
        public let unused: Set<String>

        public init(all: Set<String>, unused: Set<String>) {
            self.all = all
            self.unused = unused
        }
    }
}

extension Census.Unused.Names {
    public init(_ report: Census.Unused) {
        let all = Set(report.symbols.map(\.word))
        self.init(all: all, unused: all.subtracting(report.symbols.filter { !$0.dependents.isEmpty }.map(\.word)))
    }
}
