#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version36 {}
    }

    extension Census_Schema.Version36 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(#"ALTER TABLE "placements" ADD COLUMN "former" TEXT"#, as: Void.self)
            ]
        }
    }
#endif
