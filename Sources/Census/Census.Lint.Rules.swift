extension Census.Lint {
    /// The lint counts by rule: the fleet's `totals`, and the `counts` of each repository when one repository or one
    /// rule is asked.
    public struct Rules: Hashable, Sendable {
        public let totals: [Census.Lint.Total]
        public let counts: [Census.Lint.Count]

        public init(totals: [Census.Lint.Total], counts: [Census.Lint.Count]) {
            self.totals = totals
            self.counts = counts
        }
    }
}
