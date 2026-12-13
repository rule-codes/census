#if SQL
    public import Census
    public import SQL

    extension Census.Namesake {
        public enum Atom: SQL::SQL.Alias {}
    }
#endif
