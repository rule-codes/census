#if Store
    public import Census
    import Census_Store
    import Git
    public import ISO_9075_Call_Level_Interface
    import Tagged
    import Time

    extension Census.Laws {
        public static func interface<Database: ISO.`9075`.Database>(
            on database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            let repository: Census.Repository.ID = "rule-codes/Box"
            func read(_ head: Swift.String, at seconds: Swift.Int64, _ symbols: [Census.Interface.Symbol]) -> Census.Interface {
                .init(
                    repository: repository,
                    head: Git.Object.ID(rawValue: Swift.String(repeating: head, count: 40))!,
                    platform: "linux",
                    run: "https://invented.example/runs/\(seconds)",
                    at: .init(secondsSinceUnixEpoch: seconds),
                    symbols: symbols
                )
            }
            let box = Census.Interface.Symbol(
                module: "Box",
                kind: "struct",
                name: "Box",
                declaration: "struct Box<Value>",
                conformances: ["Swift.Sendable where Value: Sendable", "Swift.Equatable"]
            )
            let map = Census.Interface.Symbol(module: "Box", kind: "method", name: "Box.map(_:)", declaration: "func map<T>(_ transform: (Value) -> T) -> Box<T>")
            let first = read("a", at: 1_795_000_000, [box, map])
            let later = read("b", at: 1_795_000_100, [map, box])
            let earlier = read("c", at: 1_794_000_000, [box])
            let found = try await database.withRollback { connection throws(ISO.`9075`.Error) -> [Census.Interface?] in
                _ = try Census.Store<Database>.record(first, on: connection)
                let held = try Census.Store<Database>.interface(repository: "rule-codes/box", on: connection)
                _ = try Census.Store<Database>.record(later, on: connection)
                _ = try Census.Store<Database>.record(earlier, on: connection)
                return [held, try Census.Store<Database>.interface(repository: repository, on: connection)]
            }
            let asked = Census.Interface(
                repository: "rule-codes/box",
                head: first.head,
                platform: first.platform,
                run: first.run,
                at: first.at,
                symbols: first.symbols
            )
            let expected: [Census.Interface?] = [asked, later]
            let law =
                "a repository's interface is the latest one recorded, its symbols in the order given and its conformances as given; an earlier one recorded after it is not kept, and a repository is found in any case, named as asked"
            return found == expected ? [] : [.init(law: law, expected: "\(expected)", actual: "\(found)")]
        }
    }
#endif
