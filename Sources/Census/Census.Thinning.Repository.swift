public import Cardinal
public import Tagged

extension Census.Thinning {
    /// A downstream repository whose top layer (leaf, host or instance) is heavy enough to consider thinning upstream.
    public struct Repository: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let `class`: Census.Repository.Class
        public let rootLines: Cardinal
        public let leafLines: Cardinal
        public let rootTargets: Cardinal
        public let leafTargets: Cardinal
        public let signal: String

        public init(
            repository: Census.Repository.ID,
            class stated: Census.Repository.Class,
            rootLines: Cardinal,
            leafLines: Cardinal,
            rootTargets: Cardinal,
            leafTargets: Cardinal,
            signal: String
        ) {
            self.repository = repository
            self.class = stated
            self.rootLines = rootLines
            self.leafLines = leafLines
            self.rootTargets = rootTargets
            self.leafTargets = leafTargets
            self.signal = signal
        }
    }
}
