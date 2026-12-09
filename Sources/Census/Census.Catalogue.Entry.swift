public import Tagged

extension Census.Catalogue {
    /// One library of the catalogue: where it lies, the class it states, its depth, the one line GitHub shows of it,
    /// the library products its root package vends, the libraries it takes with no trait condition, and the libraries
    /// that take it so.
    public struct Entry: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let `class`: Census.Repository.Class
        /// Where its root package sits: ``Census/Graph/depths``.
        public let depth: Int
        /// What the library is, in one line; none when its repository states none.
        public let description: String?
        /// The platforms its placement states it builds for; empty is every platform.
        public let platforms: [String]
        /// The target the Embedded sweep builds; none when its placement states none.
        public let embeddedTarget: String?
        public let products: [String]
        public let takes: [Census.Repository.ID]
        public let taken: [Census.Repository.ID]

        public init(
            repository: Census.Repository.ID,
            class: Census.Repository.Class,
            depth: Int = 0,
            description: String? = nil,
            platforms: [String] = [],
            embeddedTarget: String? = nil,
            products: [String] = [],
            takes: [Census.Repository.ID] = [],
            taken: [Census.Repository.ID] = []
        ) {
            self.repository = repository
            self.class = `class`
            self.depth = depth
            self.description = description
            self.platforms = platforms
            self.embeddedTarget = embeddedTarget
            self.products = products
            self.takes = takes
            self.taken = taken
        }
    }
}

extension Census.Catalogue.Entry {
    /// The name a reader knows it by: the last component of its repository's path.
    public var name: String {
        repository.underlying.split(separator: "/").last.map(String.init) ?? repository.underlying
    }

    /// Whether `entry` targets `platform`: `platforms` empty means every platform, and `embedded` applies to atoms
    /// or packages whose placement names an Embedded target or `embedded` in `platforms`.
    public static func supports(_ entry: Self, platform: Census.Catalogue.Platform) -> Bool {
        let allows = entry.platforms.isEmpty || entry.platforms.contains(platform.rawValue)
        guard allows else { return false }
        guard platform == .embedded else { return true }
        return entry.class == .atom
            || !(entry.embeddedTarget ?? "").isEmpty
            || entry.platforms.contains(Census.Catalogue.Platform.embedded.rawValue)
    }

    /// Whether this entry targets `platform`.
    public func supports(_ platform: Census.Catalogue.Platform) -> Bool {
        Self.supports(self, platform: platform)
    }
}
