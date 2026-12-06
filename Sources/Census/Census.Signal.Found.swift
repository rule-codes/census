extension Census.Signal {
    /// One signal of one repository on one kind of build, with what it says.
    public struct Found: Hashable, Sendable {
        public let signal: Census.Signal
        public let repository: Census.Repository.ID
        public let kind: Census.Check.Kind
        public let detail: String

        public init(signal: Census.Signal, repository: Census.Repository.ID, kind: Census.Check.Kind, detail: String) {
            self.signal = signal
            self.repository = repository
            self.kind = kind
            self.detail = detail
        }
    }
}
