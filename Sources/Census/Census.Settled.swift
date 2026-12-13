public import Cardinal
public import Tagged

extension Census {
    // UNFROZEN: A record of fields still being designed.
    public struct Settled: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let path: Census.Declaration.Path
        public let kind: Census.Declaration.Kind
        public let layout: String
        public let heads: Cardinal

        public init(repository: Census.Repository.ID, path: Census.Declaration.Path, kind: Census.Declaration.Kind, layout: String, heads: Cardinal) {
            self.repository = repository
            self.path = path
            self.kind = kind
            self.layout = layout
            self.heads = heads
        }
    }
}

extension Census.Settled {
    public static let heads = 5

    public static func ordered(_ settled: [Self]) -> [Self] {
        settled.sorted { left, right in
            if left.heads != right.heads { return left.heads > right.heads }
            let (a, b) = ([left.repository.underlying, left.path.description], [right.repository.underlying, right.path.description])
            for (x, y) in zip(a, b) where x != y { return x.utf8.lexicographicallyPrecedes(y.utf8) }
            return false
        }
    }
}
