#if SQL
    public import SQL

    extension SQL::SQL.Table where QueryOutput == Self {
        public static func insertion(_ rows: [Self]) -> SQL::SQL.InsertOf<Self> {
            Self.insert { rows }
        }
    }
#endif
