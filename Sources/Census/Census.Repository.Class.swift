public import GitHub
public import Tagged

extension Census.Repository {
    /// What kind of repository one is, as it states in its own `.github/metadata.yaml`. A repository that states
    /// none, with a layer of its own or in an organization that has one, is a library.
    public enum Class: Hashable, Sendable {
        case library
        /// A library on its way to an Institute organization: it is judged as a library of the layer it states, or
        /// else of its destination's.
        case preInstitute(destination: GitHub.Owner.Login)
        /// A library that extends one framework and depends on no package: `foundation-extensions`,
        /// `swiftui-extensions` and `standard-library-extensions`. It is placed and judged as a library, but it is glue
        /// by design and stays at the layer it states, so neither `glue package` nor `layer placement` asks it.
        case extensions
        case product
        case instance
        case host
        case house
        case film
        case statute
        case statuteComposition
        /// A repository that holds no package of any of these kinds.
        case none
    }
}

extension Census.Repository.Class {
    /// The class its name and its destination state together; none when they contradict each other: a destination is
    /// stated with `pre-institute`, and only with it.
    public init?(_ name: Census.Repository.Word, destination: GitHub.Owner.Login? = nil) {
        switch (name, destination) {
        case (.preInstitute, let destination?): self = .preInstitute(destination: destination)
        case (.preInstitute, nil), (_, _?): return nil
        case (.library, nil): self = .library
        case (.extensions, nil): self = .extensions
        case (.product, nil): self = .product
        case (.instance, nil): self = .instance
        case (.host, nil): self = .host
        case (.house, nil): self = .house
        case (.film, nil): self = .film
        case (.statute, nil): self = .statute
        case (.statuteComposition, nil): self = .statuteComposition
        case (.none, nil): self = .none
        }
    }

    /// The organization a pre-Institute library is going to; no other class has one.
    public var destination: GitHub.Owner.Login? {
        if case .preInstitute(let destination) = self { destination } else { nil }
    }
}
