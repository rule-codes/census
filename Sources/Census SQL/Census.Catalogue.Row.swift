#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Catalogue {
        @Selection
        public struct Row: Equatable, Sendable {
            public let package: String
            public let name: String
        }
    }

    extension Census.Catalogue.Row {
        public typealias Statement = SQL.Expression<Census.Catalogue.Row>
    }
#endif
