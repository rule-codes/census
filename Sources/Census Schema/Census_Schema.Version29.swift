#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version29 {}
    }

    extension Census_Schema.Version29 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(#"ALTER TABLE "placements" ADD COLUMN "tagged" TEXT"#, as: Void.self)
            ]
        }
    }
#endif
