extension Census {
    /// The latest allocation count of each repository: each public call counted, and each declaration not counted with
    /// its reason, at the head its count was made; and beside them the latest hop count of each repository.
    public struct Allocations: Hashable, Sendable {
        public let counts: [Census.Allocation.Count]
        public let uncounted: [Census.Allocation.Uncounted]
        public let hops: [Census.Hop.Count]

        public init(counts: [Census.Allocation.Count], uncounted: [Census.Allocation.Uncounted], hops: [Census.Hop.Count] = []) {
            self.counts = counts
            self.uncounted = uncounted
            self.hops = hops
        }
    }
}
