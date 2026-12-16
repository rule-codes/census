#if Inventory
    import Census
    import Census_Inventory
    import GitHub
    import JSON
    import Testing

    @Suite struct `Census.Repository.Statement.Change Tests` {
        let alpha = GitHub.Repository.Slug(owner: "invented", name: "alpha")

        @Test func `a row names only the fields it holds`() throws {
            let row: JSON = .object([("repository", "invented/alpha"), ("platforms", .array(["linux"]))])
            let change = try Census.Repository.Statement.Change(row, of: alpha)
            #expect(change.named == [.platforms])
            #expect(Census.Repository.Statement(.init(class: .atom), changing: change) == .init(class: .atom, platforms: ["linux"]))
        }

        @Test func `a row that names the class as null or empty clears it`() throws {
            for value: JSON in [.null, .string("")] {
                let change = try Census.Repository.Statement.Change(.object([("repository", "invented/alpha"), ("class", value)]), of: alpha)
                #expect(change.named == [.class])
                #expect(Census.Repository.Statement(.init(class: .atom, platforms: ["linux"]), changing: change) == .init(platforms: ["linux"]))
            }
        }

        @Test func `a row's upstream counts name the proof`() throws {
            let row: JSON = .object([("repository", "invented/alpha"), ("upstream-tests", .number(3)), ("upstream-passing", .number(2))])
            let change = try Census.Repository.Statement.Change(row, of: alpha)
            #expect(change.named == [.proof])
        }
    }
#endif
