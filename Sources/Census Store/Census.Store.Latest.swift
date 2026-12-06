#if Store
    import Cardinal
    import Census
    import Census_SQL
    import Census_Schema
    import Git
    import ISO_9075_Call_Level_Interface
    import SQL
    import SQL_Macros
    import SQL_Migrations
    import Tagged
    import Time

    extension Census.Store {

        /// How many revisions have `run` as the latest run that holds them.
        @Selection
        struct Latest {
            let run: Int
            let revisions: Int
        }
    }
#endif
