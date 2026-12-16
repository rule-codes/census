#if Inventory
    public import Census
    public import GitHub
    public import JSON

    extension Census.Repository.Statement.Change {
        public init(_ row: JSON, of repository: GitHub.Repository.Slug) throws(Census.Inventory.Error) {
            var named: Set<Census.Repository.Statement.Field> = []
            for key in row.object?.map(\.key) ?? [] {
                switch key {
                case "upstream-tests", "upstream-passing": named.insert(.proof)
                default: if let field = Census.Repository.Statement.Field(rawValue: key) { named.insert(field) }
                }
            }
            self.init(try Census.Repository.Statement(row, of: repository), naming: named)
        }
    }
#endif
