extension Census.Rule {
    /// What is done about a finding of a rule: the same for each of its findings, with the finding's detail saying
    /// to what.
    public enum Action: String, CaseIterable, Hashable, Sendable {
        case lower = "move what the target takes down, or move the target into the higher package: the edge points up a layer"
        case uncycle = "break the cycle: a package cycle is allowed only for glue behind a trait"
        case nest = "nest the type under a path the package owns, or use the owner's"
        case fold = "fold the package into its parent"
        case absorb = "fold the glue into one of the packages it joins, behind a trait named for the other"
        case evaluate = "make the manifest evaluate"
        case descend = "move the package down to the layer it can sit in: it needs nothing above that layer"
        case name = "name the trait where the manifest declares the dependency"
        case unname = "remove the trait from the dependency's declaration"
    }
}

extension Census.Rule.Action {
    /// What is done about a finding of `rule`.
    public init(_ rule: Census.Rule) {
        switch rule {
        case .layerDirection: self = .lower
        case .packageCycle: self = .uncycle
        case .duplicatePath: self = .nest
        case .kindPackage: self = .fold
        case .gluePackage: self = .absorb
        case .unreadManifest: self = .evaluate
        case .layerPlacement: self = .descend
        case .unnamedTrait: self = .name
        case .unneededTrait: self = .unname
        }
    }
}

extension Census.Rule.Action: CustomStringConvertible {
    /// What is done, in words.
    public var description: String { rawValue }
}
