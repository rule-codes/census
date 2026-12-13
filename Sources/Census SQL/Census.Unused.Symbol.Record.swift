#if SQL
    public import Cardinal
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Unused.Symbol {
        // UNFROZEN: A row of a table whose columns are still being designed.
        @Table("unusedSymbols")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let ordinal: Int
            public let module: String
            public let name: String
            public let kind: String
            public let word: String
            public let dependents: String

            public init(_ symbol: Census.Unused.Symbol, of repository: Census.Repository.ID, at ordinal: Cardinal) {
                self.repository = repository.underlying.lowercased()
                self.ordinal = Int(clamping: ordinal)
                module = symbol.module
                name = symbol.name
                kind = symbol.kind
                word = symbol.word
                dependents = symbol.dependents.joined(separator: "\n")
            }
        }
    }

    extension Census.Unused.Symbol {
        public init(_ record: Record) {
            self.init(
                module: record.module,
                name: record.name,
                kind: record.kind,
                word: record.word,
                dependents: record.dependents.isEmpty ? [] : record.dependents.split(separator: "\n").map(String.init)
            )
        }
    }

    extension Census.Unused.Symbol.Record {
        public static func of(_ repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) }
        }

        public static func removal(of repository: String) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.eq(repository) }.delete()
        }
    }

    extension Census.Unused.Symbol.Record {
        public static func ordered(of repository: String) -> SQL::SQL.SelectOf<Self> {
            Self.where { $0.repository.eq(repository) }.order(by: \.ordinal)
        }
    }
#endif
