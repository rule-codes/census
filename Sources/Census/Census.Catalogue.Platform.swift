extension Census.Catalogue {
    public enum Platform: String, CaseIterable, Hashable, Sendable {
        case apple
        case linux
        case windows
        case embedded
    }
}

extension Census.Catalogue.Platform: LosslessStringConvertible {
    public var description: String { rawValue }

    public init?(_ description: String) {
        self.init(rawValue: description)
    }
}
