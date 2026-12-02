public import Package
public import Tagged

extension Package::Package.Concept {
    /// The concept a repository's name claims: its last path component, read as the name of the package it holds.
    /// `swift-atoms/swift-alpha-beta` claims `alphabeta`, and so does `rule-codes/alpha-beta`: one leading `swift-`
    /// is no part of a concept, so a name claims the same with it and without it. A name is read alone, so a package
    /// without the prefix whose concept itself starts with `swift` cannot be told from one with it.
    public init(_ repository: Census.Repository.ID) {
        let name = repository.underlying.split(separator: "/").last.map(String.init) ?? repository.underlying
        self.init(Package::Package.Name(name))
    }
}
