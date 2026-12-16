public import GitHub

extension Census.Exception {
    public struct Held: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let exception: Census.Exception
        public let state: GitHub.Issue.State?

        public init(repository: Census.Repository.ID, exception: Census.Exception, state: GitHub.Issue.State?) {
            self.repository = repository
            self.exception = exception
            self.state = state
        }
    }
}

extension Census.Exception.Held {
    public var isOpen: Bool { state == .open }
}

extension Array where Element == Census.Exception.Held {
    public func excepts(_ repository: Census.Repository.ID, from kind: Census.Check.Kind) -> Bool {
        let key = repository.underlying.lowercased()
        return contains { $0.isOpen && $0.exception.kind == kind && $0.repository.underlying.lowercased() == key }
    }
}
