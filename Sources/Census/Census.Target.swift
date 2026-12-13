public import Cardinal
public import Package
public import Package_Manager_Model
public import Path
public import Tagged

extension Census {
    public struct Target: Hashable, Sendable {
        public let package: Census.Package.ID
        public let name: Package::Package.Target.Name
        public let kind: Package::Package.Manifest.Target.Kind
        public let path: Path::Path?
        public let files: Cardinal
        public let lines: Cardinal
        public let gates: [String]
        public let reads: [String]

        public init(
            package: Census.Package.ID,
            name: Package::Package.Target.Name,
            kind: Package::Package.Manifest.Target.Kind = .regular,
            path: Path::Path?,
            files: Cardinal = 1,
            lines: Cardinal = 1,
            gates: [String] = [],
            reads: [String] = []
        ) {
            self.package = package
            self.name = name
            self.kind = kind
            self.path = path
            self.files = files
            self.lines = lines
            self.gates = gates
            self.reads = reads
        }
    }
}
