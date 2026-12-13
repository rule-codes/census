#if SQL
    public import Census
    public import SQL

    extension Census.Namesake {
        public enum Alike: SQL::SQL.Alias {}
    }
#endif
