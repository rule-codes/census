public import Cardinal
public import Package
public import Tagged

extension Census.Reference {
    public struct Unresolved: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Package.Target.Name
        public let written: Census.Reference.Name
        public var count: Cardinal

        public init(
            package: Census.Package.ID,
            target: Package::Package.Target.Name,
            written: Census.Reference.Name,
            count: Cardinal = 1
        ) {
            self.package = package
            self.target = target
            self.written = written
            self.count = count
        }
    }
}
