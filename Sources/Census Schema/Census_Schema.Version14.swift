#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        /// Version 14: each placement keeps the repository's GitHub description so placement syncs update catalogue
        /// descriptions without re-reading revisions.
        enum Version14 {}
    }

    extension Census_Schema.Version14 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(#"ALTER TABLE "placements" ADD COLUMN "description" TEXT"#, as: Void.self)
            ]
        }
    }
#endif
