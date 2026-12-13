#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version6 {}
    }

    extension Census_Schema.Version6 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    ALTER TABLE "targets" ADD COLUMN "gates" TEXT NOT NULL DEFAULT '[]'
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    ALTER TABLE "targets" ADD COLUMN "reads" TEXT NOT NULL DEFAULT '[]'
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    ALTER TABLE "packageDependencies" ADD COLUMN "conditions" TEXT NOT NULL DEFAULT '[]'
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
