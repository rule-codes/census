public import Tagged

extension Census.Package {
    /// Whether the package at `package` is a test fixture of `repository`: it lies under a directory named `Tests`
    /// inside it. A fixture is what a test reads; it is no package of the fleet, and no rule judges it.
    public static func isFixture(_ package: ID, of repository: Census.Repository.ID) -> Bool {
        let (path, root) = (package.underlying, repository.underlying)
        let inside = root == "." ? path[...] : path.hasPrefix(root + "/") ? path.dropFirst(root.count + 1) : ""
        return inside.split(separator: "/").contains("Tests")
    }
}
