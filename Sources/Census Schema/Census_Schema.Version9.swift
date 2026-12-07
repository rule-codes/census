#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        /// Version 9: the one line GitHub shows of a repository, kept with each revision as `description`.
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
