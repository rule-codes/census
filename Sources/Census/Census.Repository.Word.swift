extension Census.Repository {
    /// A class by the word its metadata's `class:` key holds.
    public enum Word: String, CaseIterable, Hashable, Sendable {
        case library
        case preInstitute = "pre-institute"
        case extensions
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

extension Census.Repository.Word {
    public init(_ class: Census.Repository.Class) {
        self =
            switch `class` {
            case .library: .library
            case .preInstitute: .preInstitute
            case .extensions: .extensions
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

extension Census.Repository.Word: CustomStringConvertible {
    /// The word the metadata and the fleet's pages spell it with.
    public var description: String { rawValue }
}
