#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version9 {}
    }

    extension Census_Schema.Version9 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    ALTER TABLE "repositoryRevisions" ADD COLUMN "description" TEXT
                    """,
                    as: Void.self
                )
            ]
        }
    }
#endif
