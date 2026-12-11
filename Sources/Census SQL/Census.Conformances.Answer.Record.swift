#if SQL
    public import Cardinal
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Conformances.Answer {
        // UNFROZEN: A row of a table whose columns are still being designed.
        @Table("conformanceAnswers")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let ordinal: Int
            public let target: String
            public let type: String
            public let conformance: String
            public let state: String
            public let frozen: Bool
            public let generic: Bool
            public let finding: String
            public let message: String

            public init(_ answer: Census.Conformances.Answer, of repository: Census.Repository.ID, at ordinal: Cardinal) {
                self.repository = repository.underlying.lowercased()
                self.ordinal = Int(clamping: ordinal)
                target = answer.target
                type = answer.type
                conformance = answer.conformance
                state = answer.state
                frozen = answer.frozen
                generic = answer.generic
                finding = answer.finding
                message = answer.message
            }
        }
    }

    extension Census.Conformances.Answer {
        public init(_ record: Record) {
            self.init(
                target: record.target,
                type: record.type,
                conformance: record.conformance,
                state: record.state,
                frozen: record.frozen,
                generic: record.generic,
                finding: record.finding,
                message: record.message
            )
        }
    }
#endif
