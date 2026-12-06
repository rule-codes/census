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

        /// A revision of a run, with its repository.
        @Selection
        struct Owned {
            let revision: Int
            let repository: Swift.String
        }
    }
#endif
