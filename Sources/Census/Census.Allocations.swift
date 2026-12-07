extension Census {
    /// The latest allocation count of each repository: each public call counted, and each declaration not counted with
    /// its reason, at the head its count was made.
    public struct Allocations: Hashable, Sendable {
        public let counts: [Census.Allocation.Count]
        public let uncounted: [Census.Allocation.Uncounted]

        public init(counts: [Census.Allocation.Count], uncounted: [Census.Allocation.Uncounted]) {
            self.counts = counts
            self.uncounted = uncounted
        }
    }
}
