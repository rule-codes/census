#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version21 {}
    }

    extension Census_Schema.Version21 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(#"ALTER TABLE "placements" ADD COLUMN "latest" TEXT"#, as: Void.self)
            ]
        }
    }
#endif
