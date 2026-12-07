public import Tagged

extension Census.Catalogue {
    /// One library of the catalogue: where it lies, the layer it is placed in, the library products its root package
    /// vends, the libraries it takes with no trait condition, and the libraries that take it so.
    public struct Entry: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let layer: Census.Layer
        public let products: [String]
        public let takes: [Census.Repository.ID]
        public let taken: [Census.Repository.ID]

        public init(
            repository: Census.Repository.ID,
            layer: Census.Layer,
            products: [String] = [],
            takes: [Census.Repository.ID] = [],
            taken: [Census.Repository.ID] = []
        ) {
            self.repository = repository
            self.layer = layer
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
