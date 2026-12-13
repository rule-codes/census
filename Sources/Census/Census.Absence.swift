extension Census {
    public enum Absence: Swift.Error, Swift.Sendable, Swift.Equatable {
        case notFound
        case unreadable
    }
}
