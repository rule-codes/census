extension Census.Catalogue {
    public enum Platform: String, CaseIterable, Hashable, Sendable {
        case apple
        case linux
        case windows
        case embedded
    }
}
