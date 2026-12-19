#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version38 {}
    }

    extension Census_Schema.Version38 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE TABLE "generalBodies" (
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id") ON DELETE CASCADE,
                        "package" TEXT NOT NULL,
                        "target" TEXT NOT NULL,
                        "declaration" TEXT NOT NULL,
                        "highest" TEXT
                    )
                    """,
                    as: Void.self
                ),
                #sql(#"CREATE INDEX "generalBodiesRevision" ON "generalBodies" ("revision")"#, as: Void.self),
            ]
        }
    }
#endif
