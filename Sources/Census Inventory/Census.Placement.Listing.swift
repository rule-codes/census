#if Inventory
    public import Census
    import GitHub
    import JSON
    import Tagged
    import Time

    extension Census.Placement.Listing {
        /// The listing the document in `bytes` holds, as ``JSON/init(_:)-(Census.Placement.Listing)`` writes it: its
        /// `owners`, `at` in seconds since the Unix epoch, and its `placements`. A document without owners or a time,
        /// a placement that is no `owner/name`, whose visibility or class this census does not know, or whose owner
        /// the listing does not name, is refused whole.
        public init(parsing bytes: [Swift.UInt8]) throws(Census.Inventory.Error) {
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(Swift.String(decoding: bytes, as: Swift.UTF8.self))
            } catch {
                throw .placement("\(error)")
            }
            guard document.isObject, let listed = document["owners"].array, !listed.isEmpty else { throw .placement("no owners") }
            guard let seconds = Int64(document["at"]) else { throw .placement("no time it was listed") }
            var owners: [GitHub.Owner.Login] = []
            for owner in listed {
                let login = Swift.String(owner)
                guard owner.isString, !login.isEmpty else { throw .placement("an owner is no login") }
                owners.append(.init(login))
            }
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
                var stated: Census.Repository.Class?
                if !row["class"].isNull {
                    let destination = row["destination"].isNull ? nil : GitHub.Owner.Login(Swift.String(row["destination"]))
                    guard
                        let word = Census.Repository.Word(rawValue: Swift.String(row["class"])),
                        let named = Census.Repository.Class(word, destination: destination)
                    else {
                        throw .placement("\(repository) states a class this census does not know")
                    }
                    stated = named
                }
                placements.append(.init(repository: repository, visibility: visibility, archived: archived, class: stated))
            }
            self.init(owners: owners, placements: placements, at: Time.Instant(secondsSinceUnixEpoch: seconds))
        }
    }
#endif
