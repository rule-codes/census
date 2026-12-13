#if SQL
    public import Census
    public import SQL

    extension Census.Rule {
        public enum Held: SQL::SQL.Alias {}
    }
#endif
