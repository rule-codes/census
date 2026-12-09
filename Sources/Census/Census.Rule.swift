import Tagged

extension Census {
    /// A fleet rule: one that needs to see more than one package, or where repositories are held, to decide.
    public enum Rule: String, CaseIterable, Hashable, Sendable {
        /// A library's root package lies on a cycle of packages whose edges no trait gates.
        case packageCycle = "package cycle"
        /// A nested path, with the requirements of the extension that declares it, is declared by the root packages of
        /// more than one library, and not by one alone whose name claims it. A top-level type is `rule codes lint`'s.
        case duplicatePath = "duplicate path"
        /// A package `x-y` that declares `X.Y` and takes `x` can be a part of `x`, once the kinds
        /// that fold before it have.
        case kindPackage = "kind package"
        /// A package declares public members and no public type, typealias or macro but enums without cases: it
        /// joins what other packages declare. A library of class `extensions` is such glue by design, and is not asked.
        case gluePackage = "glue package"
        /// A manifest of a library did not evaluate.
        case unreadManifest = "unread manifest"
        /// A library of class `composition` could be an `atom`: it takes no library that is no atom and no package
        /// outside the fleet, and no platform framework is imported where its own model is declared.
        case classPlacement = "class placement"
        /// A manifest takes a product of a dependency, a target of that product is wholly behind traits of the
        /// dependency, and the manifest asks for none of them, directly or through a trait they enable: without one
        /// the module is empty.
        case unnamedTrait = "unnamed trait"
        /// A manifest asks a dependency for a trait that changes nothing it takes: no target it takes, directly, as a
        /// target's dependency or through a re-export, is gated by it or reads it, it enables no trait, it conditions
        /// no dependency of the dependency, and no package the manifest depends on, at any depth, asks for it: one
        /// build turns on what any of them asks (R7).
        case unneededTrait = "unneeded trait"
        /// A package of a public repository depends on a repository that `census place` holds as private: nobody
        /// outside can resolve it.
        case privateDependency = "private dependency"
        /// A non-fixture package depends on an outside upstream repository that an active fork in the inventory
        /// already replaces (L8).
        case upstreamFork = "upstream fork"
        /// A cross-repository dependency violates a product, instance, host or library boundary (R6, R9, R13, L8).
        case productBoundary = "product boundary"
        /// A downstream repository declares a public non-macro type or typealias path that a placed library already
        /// declares, or that another downstream repository also declares (L8).
        case duplicateDownstream = "duplicate downstream"
    }
}

extension Census.Rule {
    /// `findings` in the order a rule's answer is given in: by package and then by detail, but for `duplicate path`
    /// and `duplicate downstream`, whose findings come path by path. Text is compared by its UTF-8 bytes, so the order
    /// is the same on every engine and under every collation a database was made with.
    public static func ordered(_ findings: [Census.Finding]) -> [Census.Finding] {
        func keys(_ finding: Census.Finding) -> (String, String) {
            switch finding.rule {
            case .duplicatePath, .duplicateDownstream: (finding.detail, finding.package.underlying)
            default: (finding.package.underlying, finding.detail)
            }
        }
        func precedes(_ first: String, _ second: String) -> Bool {
            first.utf8.lexicographicallyPrecedes(second.utf8)
        }
        return findings.sorted {
            let (first, second) = (keys($0), keys($1))
            return first.0 == second.0 ? precedes(first.1, second.1) : precedes(first.0, second.0)
        }
    }
}

extension Census.Rule: CustomStringConvertible {
    /// The word the fleet's pages spell it with.
    public var description: String { rawValue }
}
