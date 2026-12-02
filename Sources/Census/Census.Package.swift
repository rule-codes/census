public import Package
public import Tagged
public import Version

extension Census {
    /// A package: a directory with a manifest, at a repository's root or nested in it.
    public struct Package: Hashable, Sendable {
        public let id: ID
        /// The name its manifest declares.
        public let name: Package::Package.Name
        /// Whether it lies below its repository's root.
        public let isNested: Bool
        /// The tools version its manifest asks for.
        public let tools: Version.Tools

        public init(id: ID, name: Package::Package.Name, isNested: Bool = false, tools: Version.Tools) {
            self.id = id
            self.name = name
            self.isNested = isNested
            self.tools = tools
        }
    }
}

extension Census.Package {
    /// A package's path under the root the reader walked: its repository's path, plus its own for a nested one.
    public typealias ID = Tagged<Census.Package, String>
}
