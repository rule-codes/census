public import Tagged

extension Census.Thinning {
    public struct Repository: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let `class`: Census.Repository.Class
        public let root: Census.Thinning.Size
        public let leaf: Census.Thinning.Size
        public let signal: String

        public init(
            repository: Census.Repository.ID,
            class stated: Census.Repository.Class,
            root: Census.Thinning.Size,
            leaf: Census.Thinning.Size,
            signal: String
        ) {
            self.repository = repository
            self.class = stated
            self.root = root
            self.leaf = leaf
            self.signal = signal
        }
    }
}
