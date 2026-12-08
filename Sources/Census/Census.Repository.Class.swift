extension Census.Repository {
    /// What kind of repository one is, as it states with `class:` in its own `.github/metadata.yaml`. A class says
    /// what a package is, never where it sits: where it sits is its depth, which the census computes per run.
    public enum Class: String, CaseIterable, Hashable, Sendable {
        /// What must exist, and what is built from it alone.
        case atom
        /// What an external document specifies: RFC, ISO, W3C, WHATWG, a vendor's.
        case standard
        /// What composes beyond that, and every opinion.
        case composition
        /// A library that extends one framework and depends on no package: `foundation-extensions`,
        /// `swiftui-extensions` and `standard-library-extensions`. It is glue by design, so neither `glue package` nor
        /// `class placement` asks it.
        case extensions
        /// Policy, CI and tooling: `rule`, `.github`, `Issues`, `toolchain-issues`. It is placed nowhere.
        case control
        /// A drop-in fork of a library from outside. It is placed nowhere.
        case fork
        /// A library on its way to rule.codes. The metadata still spells it `pre-institute`.
        case preRuleCodes = "pre-institute"
        case product
        case instance
        case host
        case house
        case film
        case statute
        case statuteComposition = "statute-composition"
        /// A repository that holds no package of any of these kinds.
        case none
    }
}

extension Census.Repository.Class {
    /// The classes of a library the fleet rules judge, and whose root packages the graph and the catalogue hold.
    public static let libraries: [Self] = [.atom, .standard, .composition, .extensions, .preRuleCodes]
}

extension Census.Repository.Class: CustomStringConvertible {
    /// The word the metadata and the fleet's pages spell it with.
    public var description: String { rawValue }
}
