public import Package
public import Tagged
public import Version

extension Census {
    public struct Package: Hashable, Sendable {
        public let id: ID
        public let name: Package::Package.Name
        public let isNested: Bool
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
    public typealias ID = Tagged<Census.Package, String>
}

extension Census.Package {
    public static func lies(_ path: ID, in repository: Census.Repository.ID) -> Bool {
        let package = path.underlying.lowercased()
        let name = repository.underlying.lowercased()
        return package == name || package.hasPrefix(name + "/")
    }
}

extension Census.Package {
    public static func isFixture(_ package: ID, of repository: Census.Repository.ID) -> Bool {
        let (path, root) = (package.underlying, repository.underlying)
        let inside = root == "." ? path[...] : path.hasPrefix(root + "/") ? path.dropFirst(root.count + 1) : ""
        return inside.split(separator: "/").contains("Tests")
    }
}
