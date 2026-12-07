#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Catalogue {
        /// A row of ``Census/Catalogue/products(of:)``, a library product of a placed library's root package, or of
        /// ``Census/Catalogue/descriptions(of:)``, a placed library's description.
        @Selection
        public struct Row: Equatable, Sendable {
            public let package: String
            public let name: String
        }
    }

    extension Census.Catalogue.Row {
        /// A statement whose rows are these.
        public typealias Statement = SQL.Expression<Census.Catalogue.Row>
    }
#endif
