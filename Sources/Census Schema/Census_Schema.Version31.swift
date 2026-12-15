#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version31 {}
    }

    extension Census_Schema.Version31 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE TABLE "runUnsettled" (
                        "run" INTEGER PRIMARY KEY REFERENCES "runs"("id") ON DELETE CASCADE
                    )
                    """,
                    as: Void.self
                )
            ]
        }
    }
#endif
