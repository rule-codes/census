#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Thinning {
        @Selection
        public struct Library: Equatable, Sendable {
            public let package: String
            public let module: String
        }
    }

    extension Census.Thinning.Library {
        public static func statement(of run: Census.Run.ID) -> SQL.Expression<Self> {
            #sql(
                """
                WITH \(Census.Rule.placed(in: run))
                SELECT DISTINCT p."repository" AS "package", REPLACE(g."name", ' ', '_') AS "module"
                FROM \(Census.Target.Record.self) g
                JOIN "placed" p ON p."id" = g."revision"
                JOIN \(Census.Package.Record.self) o
                    ON o."revision" = g."revision" AND o."package" = g."package" AND NOT o."isNested" AND NOT o."isFixture"
                WHERE \(Census.Rule.shipped("g"))
                """,
                as: Self.self
            )
        }
    }
#endif
