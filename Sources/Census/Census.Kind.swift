public import Cardinal
public import Tagged

extension Census {
    public struct Kind: Hashable, Sendable {
        public let package: Census.Package.ID
        public let parent: Census.Package.ID
        public let standing: Standing
        public let round: Cardinal?

        public init(package: Census.Package.ID, parent: Census.Package.ID, standing: Standing, round: Cardinal? = nil) {
            self.package = package
            self.parent = parent
            self.standing = standing
            self.round = round
        }
    }
}
