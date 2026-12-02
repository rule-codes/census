public import Tagged

extension Census.Package {
    /// Whether the package at `path` lies in `repository`: its path is the repository's, or starts with it and a
    /// slash. Names are compared as GitHub compares them, without case.
    public static func lies(_ path: ID, in repository: Census.Repository.ID) -> Bool {
        let package = path.underlying.lowercased()
        let name = repository.underlying.lowercased()
        return package == name || package.hasPrefix(name + "/")
    }
}
