#if Store
    public import Tagged
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Summarizing: Sendable {
            public let kind: Census.Check.Kind
            public let day: Census.Result.Day.Number

            public init(_ kind: Census.Check.Kind, day: Census.Result.Day.Number) {
                self.kind = kind
                self.day = day
            }
        }
    }

    extension Census.Query.Summarizing: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            try Census.Result.Day.Record.summary(kind: kind.rawValue, day: day).execute(connection)
        }
    }
#endif
