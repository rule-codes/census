#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version17 {}
    }

    extension Census_Schema.Version17 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(#"DROP INDEX "declarationsShape""#, as: Void.self)
            ]
        }
    }
#endif
