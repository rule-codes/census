public import Tagged

extension Census.Catalogue {
    /// One library of the catalogue: where it lies, the layer it is placed in, the one line GitHub shows of it, the
    /// library products its root package vends, the libraries it takes with no trait condition, and the libraries that take it so.
    public struct Entry: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let layer: Census.Layer
        /// What the library is, in one line; none when its repository states none.
        public let description: String?
        public let products: [String]
        public let takes: [Census.Repository.ID]
        public let taken: [Census.Repository.ID]

        public init(
            repository: Census.Repository.ID,
            layer: Census.Layer,
            description: String? = nil,
            products: [String] = [],
            takes: [Census.Repository.ID] = [],
            taken: [Census.Repository.ID] = []
        ) {
            self.repository = repository
            self.layer = layer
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
