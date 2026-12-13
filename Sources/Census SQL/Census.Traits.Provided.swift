#if SQL
    public import Census
    public import SQL

    extension Census.Traits {
        public enum Provided: SQL::SQL.Alias {}
    }
#endif
