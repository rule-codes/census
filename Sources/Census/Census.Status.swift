public import Cardinal

extension Census {
    /// How the catalogue's libraries stand at their latest checks: how many there are, what each platform found, and
    /// how many items the work list holds.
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
    /// The status that `checks` give, the latest of each repository on each kind: one platform per kind that holds a
    /// check, in the order of the kinds.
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
