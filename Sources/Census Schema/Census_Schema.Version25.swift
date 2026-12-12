#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version25 {}
    }

    extension Census_Schema.Version25 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE TABLE "checkRequests" (
                        "repository" TEXT NOT NULL,
                        "head" TEXT NOT NULL,
                        "kind" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL,
                        PRIMARY KEY ("repository", "head", "kind")
                    )
                    """,
                    as: Void.self
                )
            ]
        }
    }
#endif
