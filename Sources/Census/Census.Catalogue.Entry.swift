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
        public let products: [String]
        public let takes: [Census.Repository.ID]
        public let taken: [Census.Repository.ID]

        public init(
            repository: Census.Repository.ID,
            class: Census.Repository.Class,
            depth: Int = 0,
            description: String? = nil,
            products: [String] = [],
            takes: [Census.Repository.ID] = [],
            taken: [Census.Repository.ID] = []
        ) {
            self.repository = repository
            self.class = `class`
            self.depth = depth
            self.description = description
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
}
