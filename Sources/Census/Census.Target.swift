public import Cardinal
public import Package
public import Package_Manager_Model
public import Path
public import Tagged

extension Census {
    /// A target a manifest declares.
    public struct Target: Hashable, Sendable {
        public let package: Census.Package.ID
        public let name: Package::Package.Target.Name
        public let kind: Package::Package.Manifest.Target.Kind
        /// Where its sources are, in the package; none when the reader found no directory for it.
        public let path: Path::Path?
        public let files: Cardinal
        public let lines: Cardinal

        public init(
            package: Census.Package.ID,
            name: Package::Package.Target.Name,
            kind: Package::Package.Manifest.Target.Kind = .regular,
            path: Path::Path?,
            files: Cardinal = 1,
            lines: Cardinal = 1
        ) {
            self.package = package
            self.name = name
            self.kind = kind
            self.path = path
            self.files = files
            self.lines = lines
        }
    }
}
