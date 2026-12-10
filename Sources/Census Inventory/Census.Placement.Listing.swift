#if Inventory
    public import Census
    public import GitHub
    public import JSON
    import Tagged
    import Time

    extension Census.Placement.Listing {
        public init(parsing bytes: [Swift.UInt8]) throws(Census.Inventory.Error) {
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(Swift.String(decoding: bytes, as: Swift.UTF8.self))
            } catch {
                throw .placement("\(error)")
            }
            guard document.isObject, let listed = document["owners"].array else { throw .placement("no owners") }
            guard let seconds = Int64(document["at"]) else { throw .placement("no time it was listed") }
            func logins(_ values: [JSON]) throws(Census.Inventory.Error) -> [GitHub.Owner.Login] {
                var logins: [GitHub.Owner.Login] = []
                for value in values {
                    let login = Swift.String(value)
                    guard value.isString, !login.isEmpty else { throw .placement("an owner is no login") }
                    logins.append(.init(login))
                }
                return logins
            }
            let owners = try logins(listed)
            let gone = try logins(document["gone"].array ?? [])
            guard !owners.isEmpty || !gone.isEmpty else { throw .placement("no owners") }
            let named = Swift.Set(owners.map { $0.underlying.lowercased() })
            var placements: [Census.Placement] = []
            for (index, row) in (document["placements"].array ?? []).enumerated() {
                guard let repository = GitHub.Repository.Slug(Swift.String(row["repository"])) else {
                    throw .placement("placement \(index) names no owner/name")
                }
                guard named.contains(repository.owner.underlying.lowercased()) else {
                    throw .placement("\(repository) is of an owner the listing does not name")
                }
                guard let visibility = GitHub.Repository.Visibility(rawValue: Swift.String(row["visibility"])) else {
                    throw .placement("\(repository) has no visibility this census knows")
                }
                guard let archived = Bool(row["archived"]) else { throw .placement("\(repository) does not say whether it is archived") }
                let description =
                    row["description"].isString && !Swift.String(row["description"]).isEmpty
                    ? Swift.String(row["description"]) : nil
                placements.append(
                    .init(
                        repository: repository,
                        visibility: visibility,
                        archived: archived,
                        description: description,
                        statement: try .init(row, of: repository)
                    )
                )
            }
            self.init(
                owners: owners,
                placements: placements,
                at: Time.Instant(secondsSinceUnixEpoch: seconds),
                complete: Bool(document["complete"]) ?? true,
                gone: gone
            )
        }
    }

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
