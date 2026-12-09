extension Census.Catalogue {
    /// A target platform a visitor may filter the catalogue by.
    public enum Platform: String, CaseIterable, Hashable, Sendable {
        case apple
        case linux
        case windows
        case embedded
    }
}
