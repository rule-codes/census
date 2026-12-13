extension Census {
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
