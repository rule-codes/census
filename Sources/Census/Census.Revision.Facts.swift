import Package
import Package_Manager_Model
public import Tagged

extension Census.Revision {
    /// Everything read from one revision: its packages and what they declare.
    public struct Facts: Hashable, Sendable {
        public let revision: Census.Revision
        /// The class census's inventory holds for its repository. The store sets it from the inventory when it stores
        /// the run and whenever the inventory changes; a revision read from a checkout has none.
        public var `class`: Census.Repository.Class?
        /// The one line GitHub shows of the repository, as its listing stated it when the revision was read; none
        /// when it has none or the reader was given none.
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
            self.uses = uses
            self.references = references
            self.failures = failures
        }
    }
}

extension Census.Revision.Facts {
    /// The version of what a reader reads from a revision and what the store derives from it. A clean revision is
    /// stored once per version, so a change to a fact, to how one is read, or to a column derived at ingest bumps it,
    /// and the next run reads every repository again.
    public static let version: Version = 7

    /// The version of a reader, as ``version`` states it.
    public typealias Version = Tagged<Census.Revision.Facts, Int>
}

extension Census.Revision.Facts {
    /// The targets a library product ships, per package: each target a library product names, and every target of
    /// the package that one of those depends on. What a library declares to its consumers is declared in these. A
    /// macro or plugin target runs on the host and is no module of the library: neither it nor what it depends on is
    /// shipped through it.
    public var exposed: Set<Census.Revision.Exposed> {
        var edges: [Census.Revision.Exposed: [Census.Revision.Exposed]] = [:]
        for dependency in requirements where dependency.kind == .target {
            edges[.init(package: dependency.package, target: dependency.target), default: []]
                .append(.init(package: dependency.package, target: .init(dependency.name)))
        }
        let hosted = Set(targets.filter { $0.kind == .macro || $0.kind == .plugin }.map { Census.Revision.Exposed(package: $0.package, target: $0.name) })
        var reached: Set<Census.Revision.Exposed> = []
        var pending: [Census.Revision.Exposed] = []
        for product in products {
            guard case .library = product.kind else { continue }
            pending += product.targets.map { .init(package: product.package, target: $0) }
        }
        while let next = pending.popLast() {
            guard !hosted.contains(next), reached.insert(next).inserted else { continue }
            pending += edges[next] ?? []
        }
        return reached
    }
}

extension Census.Revision.Facts {
    /// What a store keeps of `facts`: everything but its extensions, its member uses, its written references, and
    /// the declarations and members that are not public. A store that ingests this stores what it stores of `facts`,
    /// and a document of it is a fraction of the size.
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
