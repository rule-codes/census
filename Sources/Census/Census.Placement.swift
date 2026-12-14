public import Cardinal
public import GitHub

extension Census {
    public struct Placement: Hashable, Sendable {
        public let repository: GitHub.Repository.Slug
        public let visibility: GitHub.Repository.Visibility
        public let archived: Bool
        public let description: String?
        public let statement: Census.Repository.Statement
        public let depth: Cardinal?

        public init(
            repository: GitHub.Repository.Slug,
            visibility: GitHub.Repository.Visibility,
            archived: Bool,
            description: String? = nil,
            statement: Census.Repository.Statement = .init(),
            depth: Cardinal? = nil
        ) {
            self.repository = repository
            self.visibility = visibility
            self.archived = archived
            self.description = description
            self.statement = statement
            self.depth = depth
        }
    }
}

extension Census.Placement {
    public func at(depth: Cardinal?) -> Self { Self.at(self, depth: depth) }

    public var `class`: Census.Repository.Class? { Census.Repository.Class(placement: self) }

    static func at(_ placement: Self, depth: Cardinal?) -> Self {
        .init(
            repository: placement.repository,
            visibility: placement.visibility,
            archived: placement.archived,
            description: placement.description,
            statement: placement.statement,
            depth: depth
        )
    }
}

extension Census.Repository.Class {
    init?(placement: Census.Placement) {
        guard let stated = placement.statement.class else { return nil }
        self = stated
    }
}

extension Census.Placement {
    public var organization: GitHub.Owner.Login { Self.organization(of: self) }

    public var isFound: Bool { Self.isFound(self) }

    public func belongs(in organization: GitHub.Owner.Login) -> Bool { Self.belongs(self, in: organization) }

    static func organization(of placement: Self) -> GitHub.Owner.Login {
        if let stated = placement.statement.organization, !stated.isEmpty { return GitHub.Owner.Login(stated) }
        let slug = "\(placement.repository)"
        return GitHub.Owner.Login(slug.split(separator: "/").first.map(String.init) ?? slug)
    }

    static func isFound(_ placement: Self) -> Bool {
        guard !placement.archived else { return false }
        guard let stated = placement.class else { return true }
        return stated == .fork || Census.Repository.Class.libraries.contains(stated)
    }

    static func belongs(_ placement: Self, in organization: GitHub.Owner.Login) -> Bool {
        placement.isFound && placement.organization.underlying.lowercased() == organization.underlying.lowercased()
    }
}
