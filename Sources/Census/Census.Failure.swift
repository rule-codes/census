public import Tagged

extension Census {
    /// A package the reader could not read, and why. It has no other fact.
    public struct Failure: Hashable, Sendable {
        public let package: Census.Package.ID
        public let reason: String

        public init(
            package: Census.Package.ID,
            reason: String
        ) {
            self.package = package
            self.reason = reason
        }
    }
}
