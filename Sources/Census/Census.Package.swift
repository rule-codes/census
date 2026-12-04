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

extension Census.Package {
    /// Whether the package at `path` lies in `repository`: its path is the repository's, or starts with it and a
    /// slash. Names are compared as GitHub compares them, without case.
    public static func lies(_ path: ID, in repository: Census.Repository.ID) -> Bool {
        let package = path.underlying.lowercased()
        let name = repository.underlying.lowercased()
        return package == name || package.hasPrefix(name + "/")
    }
}

extension Census.Package {
    /// Whether the package at `package` is a test fixture of `repository`: it lies under a directory named `Tests`
    /// inside it. A fixture is what a test reads; it is no package of the fleet, and no rule judges it.
    public static func isFixture(_ package: ID, of repository: Census.Repository.ID) -> Bool {
        let (path, root) = (package.underlying, repository.underlying)
        let inside = root == "." ? path[...] : path.hasPrefix(root + "/") ? path.dropFirst(root.count + 1) : ""
        return inside.split(separator: "/").contains("Tests")
    }
}
