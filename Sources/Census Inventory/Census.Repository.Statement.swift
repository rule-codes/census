#if Inventory
    import Cardinal
    public import Census
    public import GitHub
    public import JSON
    import Time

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
            var proof: Census.Repository.Statement.Proof?
            if !row["upstream-tests"].isNull || !row["upstream-passing"].isNull {
                guard
                    let tests = Swift.Int(row["upstream-tests"]).flatMap(Swift.UInt.init(exactly:)),
                    let passing = Swift.Int(row["upstream-passing"]).flatMap(Swift.UInt.init(exactly:)),
                    let counted = Census.Repository.Statement.Proof(tests: Cardinal(tests), passing: Cardinal(passing))
                else {
                    throw .placement("\(repository) states upstream-tests and upstream-passing that are no two counts, the second at most the first")
                }
                proof = counted
            }
            var layer: Census.Repository.Layer?
            if let word = text("layer") {
                guard let named = Census.Repository.Layer(rawValue: word) else {
                    throw .placement("\(repository) states a layer that is none of \(Census.Repository.Layer.allCases.map(\.rawValue).joined(separator: ", "))")
                }
                layer = named
            }
            var differences: [Swift.String]?
            if !row["differences"].isNull {
                guard let listed = row["differences"].array, listed.allSatisfy(\.isString) else {
                    throw .placement("\(repository) states differences that are no list of texts")
                }
                differences = listed.map { Swift.String($0) }
            }
            var tagged: [Swift.String]?
            if !row["tagged"].isNull {
                guard let listed = row["tagged"].array, listed.allSatisfy(\.isString) else {
                    throw .placement("\(repository) states tagged: no list of texts")
                }
                tagged = listed.map { Swift.String($0) }
            }
            var exceptions: [Census.Exception] = []
            if !row["exceptions"].isNull {
                guard let listed = row["exceptions"].array else {
                    throw .placement("\(repository) states exceptions that are no list")
                }
                for item in listed {
                    guard let kind = Census.Check.Kind(rawValue: Swift.String(item["kind"])) else {
                        throw .placement("\(repository) states an exception from a kind of check this census does not know")
                    }
                    guard let issue = Census.Exception.Issue(Swift.String(item["issue"])) else {
                        throw .placement("\(repository) states an exception whose issue is no owner/name#number")
                    }
                    let who = item["who"].isString ? Swift.String(item["who"]) : ""
                    guard !who.isEmpty else {
                        throw .placement("\(repository) states an exception that does not say who states it")
                    }
                    let at = Swift.Int(item["at"]).map { Time.Instant(secondsSinceUnixEpoch: Swift.Int64($0)) }
                    exceptions.append(.init(kind: kind, issue: issue, who: who, at: at))
                }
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
                latest: text("latest"),
                organization: text("organization"),
                layer: layer,
                proof: proof,
                differences: differences,
                tagged: tagged,
                exceptions: exceptions
            )
        }
    }
#endif
