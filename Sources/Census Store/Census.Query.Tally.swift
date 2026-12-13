#if Store
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Tally: Sendable {
            public init() {}
        }
    }

    extension Census.Query.Tally: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Tally {
            .init(
                revisions: try Census.Revision.Record.fetch.count(connection),
                packages: try Census.Package.Record.fetch.count(connection),
                dependencies: try Census.Dependency.Record.fetch.count(connection),
                products: try Census.Product.Record.fetch.count(connection),
                targets: try Census.Target.Record.fetch.count(connection),
                declarations: try Census.Declaration.Record.fetch.count(connection),
                traits: try Census.Trait.Record.fetch.count(connection),
                requirements: try Census.Requirement.Record.fetch.count(connection),
                imports: try Census.Import.Record.fetch.count(connection),
                failures: try Census.Failure.Record.fetch.count(connection)
            )
        }
    }
#endif
