#if Inventory
    import Cardinal
    import Census
    import Census_Inventory
    import GitHub
    import JSON
    import Tagged
    import Testing
    import Time

    @Suite struct `Census.Placement.Listing Tests` {
        @Test func `a listing reads back the organization of a repository and a fork's proof and differences`() throws {
            let stated = Census.Repository.Statement(
                class: .fork,
                upstream: "https://github.com/outside/alpha",
                matches: "1.0.0",
                organization: "invented-forks",
                proof: .init(tests: 12, passing: 11),
                differences: ["`first` does not exist, by its reason.", "The floor is Swift 6.4."]
            )
            let fork = Census.Placement(repository: .init(owner: "invented-forks", name: "outside-alpha"), visibility: .public, archived: false, statement: stated)
            let bare = Census.Placement(
                repository: .init(owner: "invented-forks", name: "outside-beta"),
                visibility: .public,
                archived: false,
                statement: .init(class: .fork, differences: [])
            )
            let listing = Census.Placement.Listing(owners: ["invented-forks"], placements: [fork, bare], at: .init(secondsSinceUnixEpoch: 2), complete: false)
            let written = JSON(listing).serialize()
            #expect(try Census.Placement.Listing(parsing: Array(written.utf8)) == listing)
            #expect(written.contains(#""upstream-tests":12,"upstream-passing":11"#))
        }

        @Test func `a listing gives the layer and platform only for a platform package, and reads it back`() throws {
            let platform = Census.Placement(
                repository: .init(owner: "invented", name: "posix"),
                visibility: .public,
                archived: false,
                statement: .init(class: .composition, layer: .retry)
            )
            let other = Census.Placement(repository: .init(owner: "invented", name: "alpha"), visibility: .public, archived: false, statement: .init(class: .composition))
            let listing = Census.Placement.Listing(owners: ["invented"], placements: [platform, other], at: .init(secondsSinceUnixEpoch: 2), complete: false)
            let written = JSON(listing).serialize()
            #expect(try Census.Placement.Listing(parsing: Array(written.utf8)) == listing)
            #expect(written.ranges(of: #""platform":true"#).count == 1)
            #expect(written.ranges(of: #""layer":"retry""#).count == 1)
            #expect(!written.contains(#""platform":false"#))
        }

        @Test func `a listing gives a fork's tags on its upstream's history, and reads them back`() throws {
            let fork = Census.Placement(
                repository: .init(owner: "invented-forks", name: "outside-alpha"),
                visibility: .public,
                archived: false,
                statement: .init(class: .fork, upstream: "https://github.com/outside/alpha", tagged: ["1.0.0 abc"])
            )
            let clean = Census.Placement(
                repository: .init(owner: "invented-forks", name: "outside-beta"),
                visibility: .public,
                archived: false,
                statement: .init(class: .fork, upstream: "https://github.com/outside/beta", tagged: [])
            )
            let listing = Census.Placement.Listing(owners: ["invented-forks"], placements: [fork, clean], at: .init(secondsSinceUnixEpoch: 2), complete: false)
            let written = JSON(listing).serialize()
            #expect(try Census.Placement.Listing(parsing: Array(written.utf8)) == listing)
            #expect(written.contains(#""tagged":["1.0.0 abc"]"#))
            #expect(written.contains(#""tagged":[]"#))
        }

        @Test func `a row with more passing tests than tests, or one count alone, is refused`() {
            for counts in [#""upstream-tests":1,"upstream-passing":2"#, #""upstream-tests":1"#, #""differences":"one""#, #""layer":"above""#, #""tagged":"1.0.0""#] {
                let text = #"{"owners":["invented-forks"],"at":1,"placements":[{"repository":"invented-forks/outside-alpha","visibility":"public","archived":false,\#(counts)}]}"#
                #expect(throws: Census.Inventory.Error.self) {
                    try Census.Placement.Listing(parsing: Array(text.utf8))
                }
            }
        }
    }
#endif
