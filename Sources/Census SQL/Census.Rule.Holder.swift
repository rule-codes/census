#if SQL
    public import Census
    public import SQL

    extension Census.Rule {
        public enum Holder: SQL::SQL.Alias {}
    }
#endif
