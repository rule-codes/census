#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version7 {}
    }

    extension Census_Schema.Version7 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE TABLE "signals" (
                        "repository" TEXT NOT NULL,
                        "kind" TEXT NOT NULL,
                        "signal" TEXT NOT NULL,
                        "detail" TEXT NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE UNIQUE INDEX "signalsKey" ON "signals" ("repository", "kind", "signal")
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
