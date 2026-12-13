#if SQL
    public import Census
    public import SQL

    extension Census.Namesake {
        public enum Membership: SQL::SQL.Alias {}
    }
#endif
