extension Census.Repository.Class {
    /// A class by the word its metadata's `class:` key holds.
    public enum Name: String, CaseIterable, Hashable, Sendable {
        case library
        case preInstitute = "pre-institute"
        case product
        case instance
        case host
        case house
        case film
        case statute
        case statuteComposition = "statute-composition"
        case none
    }
}

extension Census.Repository.Class.Name {
    public init(_ class: Census.Repository.Class) {
        self =
            switch `class` {
            case .library: .library
            case .preInstitute: .preInstitute
            case .product: .product
            case .instance: .instance
            case .host: .host
            case .house: .house
            case .film: .film
            case .statute: .statute
            case .statuteComposition: .statuteComposition
            case .none: .none
            }
    }
}
