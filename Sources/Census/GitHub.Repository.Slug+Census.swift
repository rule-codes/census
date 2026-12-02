public import GitHub_Standard
import Tagged

extension GitHub.Repository.Slug {
    /// The repository on github.com a package dependency names. A path or registry dependency names none, and
    /// neither does a URL on another host: `GitHub.Repository.Slug.init?(remote:)` reads it.
    public init?(_ dependency: Census.Package.Dependency) {
        guard dependency.kind == .url else { return nil }
        self.init(remote: dependency.location)
    }
}
