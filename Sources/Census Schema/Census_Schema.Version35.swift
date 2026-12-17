#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version35 {}
    }

    extension Census_Schema.Version35 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    DELETE FROM "lint"
                    WHERE EXISTS (SELECT 1 FROM "placements" WHERE "lint"."repository" LIKE "placements"."owner" || '/%')
                    AND NOT EXISTS (
                        SELECT 1 FROM "placements"
                        WHERE "placements"."owner" || '/' || LOWER("placements"."name") = "lint"."repository"
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    DELETE FROM "lintRules"
                    WHERE EXISTS (SELECT 1 FROM "placements" WHERE "lintRules"."repository" LIKE "placements"."owner" || '/%')
                    AND NOT EXISTS (
                        SELECT 1 FROM "placements"
                        WHERE "placements"."owner" || '/' || LOWER("placements"."name") = "lintRules"."repository"
                    )
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
