extension Census.Repository {
    public enum Class: String, CaseIterable, Hashable, Sendable {
        case atom
        case standard
        case composition
        case extensions
        case control
        case fork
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

extension Census.Repository.Class {
    public static let libraries: [Self] = [.atom, .standard, .composition, .extensions, .preInstitute]

    public static let downstream: [Self] = [.product, .instance, .host, .film, .statuteComposition]
}

extension Census.Repository.Class: CustomStringConvertible {
    public var description: String { rawValue }
}

extension Census.Repository.Class: LosslessStringConvertible {
    public init?(_ description: String) {
        self.init(rawValue: description)
    }
}
