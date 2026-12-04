#if SQL
    public import Census
    import Package
    import Package_Manager_Model
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Product {
        @Table("products")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let name: String
            /// `library`, `executable` or `plugin`.
            public let kind: String
            /// How a library is linked: `automatic`, `static` or `dynamic`; none for any other kind.
            public let library: String?
            public let targets: String

            public init(_ product: Census.Product, revision: Census.Revision.ID) {
                self.revision = revision.underlying
                package = product.package.underlying
                name = product.name.underlying
                switch product.kind {
                case .library(let type):
                    kind = "library"
                    library = type.rawValue

                case .executable:
                    kind = "executable"
                    library = nil

                case .plugin:
                    kind = "plugin"
                    library = nil
                }
                targets = Census.Stored.list(product.targets.map(\.underlying))
            }
        }
    }
#endif
