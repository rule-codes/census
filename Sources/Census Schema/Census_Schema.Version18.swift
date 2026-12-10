#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version18 {}
    }

    extension Census_Schema.Version18 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE TABLE "verdicts" (
                        "report" TEXT NOT NULL,
                        "key" TEXT NOT NULL,
                        "verdict" TEXT NOT NULL,
                        "job" INTEGER,
                        "reason" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL
                    )
                    """,
                    as: Void.self
                )
            ]
        }
    }
#endif
