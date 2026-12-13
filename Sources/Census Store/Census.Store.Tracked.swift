#if Store
    import Cardinal
    import Census
    import Census_Rules
    import Census_Schema
    import Census_SQL
    import Git
    import GitHub
    import ISO_9075_Call_Level_Interface
    import SQL
    import SQL_Macros
    import SQL_Migrations
    import Tagged
    import Time

    extension Census.Store {
        struct Tracked {
            let repository: Swift.String
            let head: Swift.String
            let declarations: [Census.Declaration.Record]
        }
    }
#endif
