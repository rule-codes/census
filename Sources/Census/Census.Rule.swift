import Tagged

extension Census {
    /// A fleet rule: one that needs to see more than one package, or the fleet's layers, to decide.
    public enum Rule: String, CaseIterable, Hashable, Sendable {
        /// A package takes a library in a higher layer: one of its regular targets takes a product of it, with a trait
        /// condition or without.
        case layerDirection = "layer direction"
        /// A library's root package lies on a cycle of packages whose edges no trait gates.
        case packageCycle = "package cycle"
        /// A nested path, with the requirements of the extension that declares it, is declared by the root packages of
        /// more than one library, and not by one alone whose name claims it. A top-level type is `institute lint`'s.
        case duplicatePath = "duplicate path"
        /// A package `swift-x-y` that declares `X.Y` and takes `swift-x` can be a part of `swift-x`, once the kinds
        /// that fold before it have.
        case kindPackage = "kind package"
        /// A package declares public members and no public type, typealias or macro but enums without cases: it
        /// joins what other packages declare. A library of class `extensions` is such glue by design, and is not asked.
        case gluePackage = "glue package"
        /// A manifest of a library did not evaluate.
        case unreadManifest = "unread manifest"
        /// A composition needs nothing above the atoms: it takes no library above them and no package outside the
        /// fleet, and no platform framework is imported where its own model is declared. A library of class `extensions`
        /// stays at the layer it states, and is not asked.
        case layerPlacement = "layer placement"
        /// A manifest takes a product of a dependency, a target of that product is wholly behind traits of the
        /// dependency, and the manifest asks for none of them, directly or through a trait they enable: without one
        /// the module is empty.
        case unnamedTrait = "unnamed trait"
        /// A manifest asks a dependency for a trait that changes nothing it takes: no target it takes, directly, as a
        /// target's dependency or through a re-export, is gated by it or reads it, it enables no trait, it conditions
        /// no dependency of the dependency, and no package the manifest depends on, at any depth, asks for it: one
        /// build turns on what any of them asks (R7).
        case unneededTrait = "unneeded trait"
    }
}

extension Census.Rule {
    /// `findings` in the order a rule's answer is given in: by package and then by detail, but for `duplicate path`,
    /// whose findings come path by path. Text is compared by its UTF-8 bytes, so the order is the same on every
    /// engine and under every collation a database was made with.
    public static func ordered(_ findings: [Census.Finding]) -> [Census.Finding] {
        func keys(_ finding: Census.Finding) -> (String, String) {
            switch finding.rule {
            case .duplicatePath: (finding.detail, finding.package.underlying)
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
    /// The word the metadata and the fleet's pages spell it with.
    public var description: String { rawValue }
}
