#if SQL
    public import Census
    public import SQL

    extension Census.Rule {
        public enum Origin: SQL::SQL.Alias {}
    }
#endif
