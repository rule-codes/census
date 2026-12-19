#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Body {
        @Table("generalBodies")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let target: String
            public let declaration: String
            public let highest: String?

            public init(_ body: Census.Body, revision: Census.Revision.ID) {
                self.revision = revision.underlying
                package = body.package.underlying
                target = body.target.underlying
                declaration = Census.Body.declaration(body)
                highest = body.highest?.underlying
            }
        }
    }

    extension Census.Body.Record {
        public static func removal(of revisions: [Int]) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.revision.in(revisions) }.delete()
        }
    }
#endif
