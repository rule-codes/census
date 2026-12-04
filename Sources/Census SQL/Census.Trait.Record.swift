#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Trait {
        @Table("packageTraits")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let name: String
            public let enables: String

            public init(_ trait: Census.Trait, revision: Census.Revision.ID) {
                self.revision = revision.underlying
                package = trait.package.underlying
                name = trait.name
                enables = Census.Stored.list(trait.enables)
            }
        }
    }
#endif
