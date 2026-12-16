extension Census.Catalogue {
    public enum Order: Swift.String, Swift.CaseIterable, Swift.Hashable, Swift.Sendable {
        case name
        case used
        case depth
        case products
    }
}

extension Census.Catalogue.Order: LosslessStringConvertible {
    public var description: String { rawValue }

    public init?(_ description: String) {
        self.init(rawValue: description)
    }
}
