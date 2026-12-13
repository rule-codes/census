#if Inventory
    public import Census
    public import GitHub
    public import JSON

    extension Census.Repository.Statement {
        public init(_ row: JSON, of repository: GitHub.Repository.Slug) throws(Census.Inventory.Error) {
            func text(_ key: Swift.String) -> Swift.String? {
                row[key].isString && !Swift.String(row[key]).isEmpty ? Swift.String(row[key]) : nil
            }
            var stated: Census.Repository.Class?
            if let word = text("class") {
                guard let named = Census.Repository.Class(rawValue: word) else {
                    throw .placement("\(repository) states a class this census does not know")
                }
                stated = named
            }
            var platforms: [Swift.String] = []
            if !row["platforms"].isNull {
                guard let listed = row["platforms"].array, listed.allSatisfy(\.isString) else {
                    throw .placement("\(repository) states platforms that are no list of words")
                }
                platforms = listed.map { Swift.String($0) }
            }
            self.init(
                class: stated,
                readme: text("readme"),
                platforms: platforms,
                embeddedTarget: text("embedded-target"),
                upstream: text("upstream"),
                matches: text("matches"),
                ci: text("ci"),
                role: text("role"),
                latest: text("latest")
            )
        }
    }
#endif
