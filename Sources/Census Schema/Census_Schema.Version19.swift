#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version19 {}
    }

    extension Census_Schema.Version19 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(#"ALTER TABLE "placements" ADD COLUMN "role" TEXT"#, as: Void.self)
            ]
        }
    }
#endif
