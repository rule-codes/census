public import Cardinal

extension Census.Thinning {
    public struct Size: Hashable, Sendable {
        public let lines: Cardinal
        public let targets: Cardinal

        public init(lines: Cardinal, targets: Cardinal) {
            self.lines = lines
            self.targets = targets
        }
    }
}
