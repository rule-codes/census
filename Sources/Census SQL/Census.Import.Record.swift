#if SQL
    import Cardinal
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Import {
        @Table("imports")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let target: String
            public let module: String
            /// The access level it writes; none when it writes none.
            public let access: String?
            public let isExported: Bool
            public let attributes: String
            public let condition: String
            public let files: Int

            public init(_ imported: Census.Import, revision: Census.Revision.ID) {
                self.revision = revision.underlying
                package = imported.package.underlying
                target = imported.target.underlying
                module = imported.module
                access = imported.access?.rawValue
                isExported = imported.isExported
                attributes = Census.Stored.list(imported.attributes)
                condition = imported.condition
                files = Int(clamping: imported.files)
            }
        }
    }
#endif
