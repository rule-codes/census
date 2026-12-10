#if SQL
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Interface {
        @Table("interfaces")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let head: String
            public let platform: String
            public let run: String
            public let at: Time.Instant

            public init(_ interface: Census.Interface) {
                repository = interface.repository.underlying.lowercased()
                head = interface.head.rawValue
                platform = interface.platform
                run = interface.run
                at = interface.at
            }
        }
    }
#endif
