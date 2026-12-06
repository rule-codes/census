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
        /// The traits of its package that gate every file: each file with content holds it all inside an `#if` whose
        /// first condition names each of them. Empty when one file has content outside an `#if`. Without one of them
        /// the module is empty.
        public let gates: [String]
        /// The traits of its package that an `#if` of one of its files names, or under which one of its settings
        /// applies.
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
