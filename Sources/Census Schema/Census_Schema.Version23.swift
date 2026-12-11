#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version23 {}
    }

    extension Census_Schema.Version23 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(#"ALTER TABLE "declarations" ADD COLUMN "isFrozen" BOOLEAN NOT NULL DEFAULT FALSE"#, as: Void.self),
                #sql(#"ALTER TABLE "declarations" ADD COLUMN "staysUnfrozen" BOOLEAN NOT NULL DEFAULT FALSE"#, as: Void.self),
                #sql(#"ALTER TABLE "declarations" ADD COLUMN "layout" TEXT NOT NULL DEFAULT ''"#, as: Void.self),
                #sql(
                    """
                    CREATE TABLE "layouts" (
                        "repository" TEXT NOT NULL,
                        "package" TEXT NOT NULL,
                        "path" TEXT NOT NULL,
                        "requirements" TEXT NOT NULL,
                        "layout" TEXT NOT NULL,
                        "isFrozen" BOOLEAN NOT NULL,
                        "head" TEXT NOT NULL,
                        "heads" INTEGER NOT NULL,
                        "since" TIMESTAMP WITH TIME ZONE NOT NULL,
                        PRIMARY KEY ("repository", "package", "path", "requirements")
                    )
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
