public import Cardinal

extension Census {
    public struct Status: Hashable, Sendable {
        public let packages: Cardinal
        public let platforms: [Platform]
        public let work: Cardinal

        public init(packages: Cardinal, platforms: [Platform], work: Cardinal) {
            self.packages = packages
            self.platforms = platforms
            self.work = work
        }
    }
}

extension Census.Status {
    public init(packages: Cardinal, checks: [Census.Check], work: Cardinal) {
        self.init(
            packages: packages,
            platforms: Census.Check.Kind.allCases.compactMap { kind in
                let held = checks.filter { $0.kind == kind }
                guard !held.isEmpty else { return nil }
                return Platform(
                    kind: kind,
                    green: Cardinal(UInt(held.count { $0.state == .green })),
                    red: Cardinal(UInt(held.count { $0.state == .red })),
                    excepted: Cardinal(UInt(held.count { $0.state == .excepted })),
                    unchecked: Cardinal(UInt(held.count { !$0.state.isVerdict }))
                )
            },
            work: work
        )
    }
}
