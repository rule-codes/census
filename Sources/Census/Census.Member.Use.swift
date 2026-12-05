public import Cardinal
public import Package
public import Tagged

extension Census.Member {
    /// How often a target uses a member name: `x.name` or `.name`, a call under `name(a:_:)`. By syntax alone.
    public struct Use: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Package.Target.Name
        public let name: String
        public var count: Cardinal

        public init(
            package: Census.Package.ID,
            target: Package::Package.Target.Name,
            name: String,
            count: Cardinal = 1
        ) {
            self.package = package
            self.target = target
            self.name = name
            self.count = count
        }
    }
}
