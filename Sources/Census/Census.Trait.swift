public import Tagged

extension Census {
    public struct Trait: Hashable, Sendable {
        public let package: Census.Package.ID
        public let name: String
        public let enables: [String]

        public init(
            package: Census.Package.ID,
            name: String,
            enables: [String] = []
        ) {
            self.package = package
            self.name = name
            self.enables = enables
        }
    }
}
