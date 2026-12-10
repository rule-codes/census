public import Package
public import Tagged

extension Census.Revision {
    public struct Owner: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Package.Target.Name
        public let path: Census.Declaration.Path

        public init(package: Census.Package.ID, target: Package::Package.Target.Name, path: Census.Declaration.Path) {
            self.package = package
            self.target = target
            self.path = path
        }
    }
}
