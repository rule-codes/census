extension Census {
    public struct Allocations: Hashable, Sendable {
        public let counts: [Census.Allocation.Count]
        public let uncounted: [Census.Allocation.Uncounted]
        public let hops: [Census.Hop.Count]
        public let hidden: [Census.Hidden.Count]
        public let entries: [Census.Hidden.Entry]

        public init(
            counts: [Census.Allocation.Count],
            uncounted: [Census.Allocation.Uncounted],
            hops: [Census.Hop.Count] = [],
            hidden: [Census.Hidden.Count] = [],
            entries: [Census.Hidden.Entry] = []
        ) {
            self.counts = counts
            self.uncounted = uncounted
            self.hops = hops
            self.hidden = hidden
            self.entries = entries
        }
    }
}
