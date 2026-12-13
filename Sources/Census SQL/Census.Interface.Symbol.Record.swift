#if SQL
    public import Cardinal
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Interface.Symbol {
        @Table("interfaceSymbols")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let ordinal: Int
            public let module: String
            public let kind: String
            public let name: String
            public let declaration: String
            public let conformances: String

            public init(_ symbol: Census.Interface.Symbol, of repository: Census.Repository.ID, at ordinal: Cardinal) {
                self.repository = repository.underlying.lowercased()
                self.ordinal = Int(clamping: ordinal)
                module = symbol.module
                kind = symbol.kind
                name = symbol.name
                declaration = symbol.declaration
                conformances = symbol.conformances.joined(separator: "\n")
            }
        }
    }

    extension Census.Interface.Symbol {
        public init(_ record: Record) {
            self.init(
                module: record.module,
                kind: record.kind,
                name: record.name,
                declaration: record.declaration,
                conformances: record.conformances.isEmpty ? [] : record.conformances.split(separator: "\n").map(String.init)
            )
        }
    }

    extension Census.Interface.Symbol.Record {
        public static func of(_ repository: String) -> SQL::SQL.SelectOf<Self> {
            Self.where { $0.repository.eq(repository) }.order(by: \.ordinal)
        }

        public static func removal(of repository: String) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.eq(repository) }.delete()
        }
    }
#endif
