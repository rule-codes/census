#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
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
