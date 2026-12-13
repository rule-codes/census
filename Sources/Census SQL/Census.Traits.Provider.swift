#if SQL
    public import Census
    public import SQL

    extension Census.Traits {
        public enum Provider: SQL::SQL.Alias {}
    }
#endif
