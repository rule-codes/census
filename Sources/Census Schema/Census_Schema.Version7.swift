#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        /// Version 7: the signals of rule-codes/census#8, what the results kept say of each repository and kind of build,
        /// derived again each time a sweep of that kind is recorded.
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
