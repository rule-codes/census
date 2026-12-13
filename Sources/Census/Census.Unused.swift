public import Git
public import Time

extension Census {
    // UNFROZEN: A record of fields still being designed.
    public struct Unused: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID
        public let platform: String
        public let run: String
        public let at: Time.Instant
        public let dependents: [String]
        public let symbols: [Symbol]

        public init(
            repository: Census.Repository.ID,
            head: Git.Object.ID,
            platform: String,
            run: String,
            at: Time.Instant,
            dependents: [String],
            symbols: [Symbol]
        ) {
            self.repository = repository
            self.head = head
            self.platform = platform
            self.run = run
            self.at = at
            self.dependents = dependents
            self.symbols = symbols
        }
    }
}

extension Census.Unused {
    public var unused: [Symbol] { .init(unused: self) }

    public var names: Names { .init(self) }
}

extension Array where Element == Census.Unused.Symbol {
    init(unused: Census.Unused) {
        self = unused.symbols.filter { $0.dependents.isEmpty }
    }
}
