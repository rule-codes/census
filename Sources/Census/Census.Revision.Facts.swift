import Package
import Package_Manager_Model
public import Tagged

extension Census.Revision {
    // UNFROZEN: The facts read from a revision; gains a field for each new fact.
    public struct Facts: Hashable, Sendable {
        public let revision: Census.Revision
        public var `class`: Census.Repository.Class?
        public var description: String?
        public var packages: [Census.Package]
        public var dependencies: [Census.Dependency]
        public var products: [Census.Product]
        public var targets: [Census.Target]
        public var declarations: [Census.Declaration]
        public var traits: [Census.Trait]
        public var requirements: [Census.Requirement]
        public var imports: [Census.Import]
        public var extensions: [Census.Extension]
        public var members: [Census.Member]
        public var locks: [Census.Lock]
        public var uses: [Census.Member.Use]
        public var references: [Census.Reference]
        public var failures: [Census.Failure]

        public init(
            revision: Census.Revision,
            class: Census.Repository.Class? = nil,
            description: String? = nil,
            packages: [Census.Package] = [],
            dependencies: [Census.Dependency] = [],
            products: [Census.Product] = [],
            targets: [Census.Target] = [],
            declarations: [Census.Declaration] = [],
            traits: [Census.Trait] = [],
            requirements: [Census.Requirement] = [],
            imports: [Census.Import] = [],
            extensions: [Census.Extension] = [],
            members: [Census.Member] = [],
            locks: [Census.Lock] = [],
            uses: [Census.Member.Use] = [],
            references: [Census.Reference] = [],
            failures: [Census.Failure] = []
        ) {
            self.revision = revision
            self.class = `class`
            self.description = description
            self.packages = packages
            self.dependencies = dependencies
            self.products = products
            self.targets = targets
            self.declarations = declarations
            self.traits = traits
            self.requirements = requirements
            self.imports = imports
            self.extensions = extensions
            self.members = members
            self.locks = locks
            self.uses = uses
            self.references = references
            self.failures = failures
        }
    }
}

extension Census.Revision.Facts {
    public static let version: Version = 11

    public typealias Version = Tagged<Census.Revision.Facts, Int>
}

extension Census.Revision.Facts {
    public var exposed: Set<Census.Revision.Exposed> { .init(exposed: self) }
}

extension Set where Element == Census.Revision.Exposed {
    init(exposed facts: Census.Revision.Facts) {
        var edges: [Census.Revision.Exposed: [Census.Revision.Exposed]] = [:]
        for dependency in facts.requirements where dependency.kind == .target {
            edges[.init(package: dependency.package, target: dependency.target), default: []]
                .append(.init(package: dependency.package, target: .init(dependency.name)))
        }
        let hosted = Set(facts.targets.filter { $0.kind == .macro || $0.kind == .plugin }.map { Census.Revision.Exposed(package: $0.package, target: $0.name) })
        var reached: Set<Census.Revision.Exposed> = []
        var pending: [Census.Revision.Exposed] = []
        for product in facts.products {
            guard case .library = product.kind else { continue }
            pending += product.targets.map { .init(package: product.package, target: $0) }
        }
        while let next = pending.popLast() {
            guard !hosted.contains(next), reached.insert(next).inserted else { continue }
            pending += edges[next] ?? []
        }
        self = reached
    }
}

extension Census.Revision.Facts {
    public static func stored(of facts: Self) -> Self {
        var stored = facts
        stored.declarations.removeAll { $0.access != .public }
        stored.members.removeAll { $0.access != .public }
        stored.extensions = []
        stored.uses = []
        stored.references = []
        return stored
    }
}
