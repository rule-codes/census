#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version32 {}
    }

    extension Census_Schema.Version32 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(#"ALTER TABLE "placements" ADD COLUMN "exceptions" TEXT"#, as: Void.self),
                #sql(
                    """
                    CREATE TABLE "issues" (
                        "issue" TEXT PRIMARY KEY,
                        "state" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL
                    )
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
