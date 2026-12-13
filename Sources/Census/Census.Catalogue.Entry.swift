public import Cardinal
public import Tagged

extension Census.Catalogue {
    public struct Entry: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let `class`: Census.Repository.Class
        public let depth: Cardinal
        public let description: String?
        public let platforms: [String]
        public let embeddedTarget: String?
        public let products: [String]
        public let takes: [Census.Repository.ID]
        public let taken: [Census.Repository.ID]

        public init(
            repository: Census.Repository.ID,
            class: Census.Repository.Class,
            depth: Cardinal = 0,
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
    public var name: String { String(name: self) }

    public static func supports(_ entry: Self, platform: Census.Catalogue.Platform) -> Bool {
        let allows = entry.platforms.isEmpty || entry.platforms.contains(platform.rawValue)
        guard allows else { return false }
        guard platform == .embedded else { return true }
        return entry.class == .atom
            || !(entry.embeddedTarget ?? "").isEmpty
            || entry.platforms.contains(Census.Catalogue.Platform.embedded.rawValue)
    }

    public func supports(_ platform: Census.Catalogue.Platform) -> Bool {
        Self.supports(self, platform: platform)
    }
}

extension String {
    init(name entry: Census.Catalogue.Entry) {
        self = entry.repository.underlying.split(separator: "/").last.map(String.init) ?? entry.repository.underlying
    }
}
