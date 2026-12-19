extension Census.Rule {
    // UNFROZEN: An action for each rule; gains a case for each new rule.
    public enum Action: String, CaseIterable, Hashable, Sendable {
        case uncycle = "break the cycle: a package cycle is allowed only for glue behind a trait"
        case nest = "nest the type under a path the package owns, or use the owner's"
        case fold = "fold the package into its parent"
        case absorb = "fold the glue into one of the packages it joins, behind a trait named for the other"
        case evaluate = "make the manifest evaluate"
        case reclass = "state the class it can have: it needs nothing beyond that class"
        case name = "name the trait where the manifest declares the dependency"
        case unname = "remove the trait from the dependency's declaration"
        case gate = "take the dependency under `condition: .when(traits: [...])` with a trait named for what its target adds, so a user that does not take that target resolves less"
        case condition =
            "take the dependency under `condition: .when(traits: [...])` with the trait whose code alone uses it, in every source and test target that takes it, so a user that leaves the trait off does not resolve it"
        case publish = "make the dependency public, or move what the package takes from it into a public package"
        case fork = "depend on the fork instead of the outside upstream"
        case boundary = "respect the layer boundary: depend only on upstream libraries or another product's core and Remote"
        case deduplicate = "reuse the upstream declaration, or move the shared type into a library"
        case match = "bring the fork to the upstream's newest version, and state the version it then matches"
        case restore = "restore the layout it was frozen with, or remove @frozen and freeze it again once census has read it unfrozen"
        case untag = "delete the tag from the fork: a version of a fork is a tag on the fork's own history"
        case lower = "take only platform packages of a lower layer: move what is taken into that layer, or move the package up"
        case move =
            "move the type into the package that owns its namespace: no other dependency of this package reaches that one, so it can hold the type without a cycle"
        case descend =
            "move the body into a library: it names no type of its repository, so the package it names highest, or a new library above it, can hold it"
    }
}

extension Census.Rule.Action {
    public init(_ rule: Census.Rule) {
        switch rule {
        case .packageCycle: self = .uncycle
        case .duplicatePath: self = .nest
        case .kindPackage: self = .fold
        case .gluePackage: self = .absorb
        case .unreadManifest: self = .evaluate
        case .classPlacement: self = .reclass
        case .unnamedTrait: self = .name
        case .unneededTrait: self = .unname
        case .untraitedPartialDependency: self = .gate
        case .unconditionedTraitDependency: self = .condition
        case .privateDependency: self = .publish
        case .upstreamFork: self = .fork
        case .productBoundary: self = .boundary
        case .duplicateDownstream: self = .deduplicate
        case .staleFork: self = .match
        case .frozenLayoutChange: self = .restore
        case .upstreamTag: self = .untag
        case .platformLayer: self = .lower
        case .lowerNamespace: self = .move
        case .generalBody: self = .descend
        }
    }
}

extension Census.Rule.Action: CustomStringConvertible {
    public var description: String { rawValue }
}
