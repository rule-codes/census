public import Cardinal
public import Tagged

extension Census {
    /// A kind package: a package `swift-x-y` that declares `X.Y` and takes `swift-x`, the package named for the path
    /// around it. Whether it must be a package is its standing.
    public struct Kind: Hashable, Sendable {
        public let package: Census.Package.ID
        /// The package named for the path around the kind's own: `swift-x`.
        public let parent: Census.Package.ID
        public let standing: Standing
        /// The pass in which it folds, counted from 1: a kind that waits for another kind of its parent to fold first
        /// folds in a later one. None when it does not fold.
        public let round: Cardinal?

        public init(package: Census.Package.ID, parent: Census.Package.ID, standing: Standing, round: Cardinal? = nil) {
            self.package = package
            self.parent = parent
            self.standing = standing
            self.round = round
        }
    }
}
