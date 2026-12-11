#if Store
    public import Census
    import Census_Store
    import Git
    public import ISO_9075_Call_Level_Interface
    import Tagged
    import Time

    extension Census.Laws {
        public static func reports<Database: ISO.`9075`.Database>(
            on database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            let repository: Census.Repository.ID = "rule-codes/Box"
            let heads = ["a", "b", "c"].compactMap { Git.Object.ID(rawValue: Swift.String(repeating: $0, count: 40)) }
            guard heads.count == 3 else { return [.init(law: "an invented head is a head", expected: "3 heads", actual: "\(heads.count)")] }
            func head(_ letter: Swift.String) -> Git.Object.ID { heads[["a", "b", "c"].firstIndex(of: letter) ?? 0] }
            func at(_ seconds: Swift.Int64) -> Time.Instant { .init(secondsSinceUnixEpoch: seconds) }
            func coverage(_ letter: Swift.String, _ seconds: Swift.Int64, _ state: Census.Check.State) -> Census.Coverage {
                .init(
                    repository: repository,
                    head: head(letter),
                    platform: "linux",
                    run: "https://invented.example/runs/\(seconds)",
                    at: at(seconds),
                    state: state,
                    lines: 10,
                    executedLines: state == .green ? 10 : 7,
                    passed: true,
                    functions: [
                        .init(target: "Box", name: "Box.map(_:)", file: "Sources/Box/Box.swift", line: 4, count: state == .green ? 2 : 0, state: state == .green ? .executed : .never),
                        .init(target: "Box", name: "Box.metal", state: .absent),
                    ]
                )
            }
            func conformances(_ letter: Swift.String, _ seconds: Swift.Int64) -> Census.Conformances {
                .init(
                    repository: repository,
                    head: head(letter),
                    platform: "linux",
                    run: "https://invented.example/runs/\(seconds)",
                    at: at(seconds),
                    state: .red,
                    types: 1,
                    answers: [
                        .init(target: "Box", type: "Box", conformance: "Sendable", state: "declared", generic: true, finding: "declared and inferred"),
                        .init(target: "Box", type: "Box", conformance: "Hashable", state: "missing", generic: true, message: "Value is not Hashable"),
                    ]
                )
            }
            func unused(_ letter: Swift.String, _ seconds: Swift.Int64) -> Census.Unused {
                .init(
                    repository: repository,
                    head: head(letter),
                    platform: "linux",
                    run: "https://invented.example/runs/\(seconds)",
                    at: at(seconds),
                    dependents: ["rule-codes/crate", "rule-codes/shelf"],
                    symbols: [
                        .init(module: "Box", name: "Box", kind: "struct", word: "Box", dependents: ["rule-codes/crate"]),
                        .init(module: "Box", name: "Box.flatten()", kind: "method", word: "flatten"),
                    ]
                )
            }
            let first = (coverage("a", 1_795_000_000, .red), conformances("a", 1_795_000_000), unused("a", 1_795_000_000))
            let later = (coverage("b", 1_795_000_100, .green), conformances("b", 1_795_000_100), unused("b", 1_795_000_100))
            let earlier = (coverage("c", 1_794_000_000, .red), conformances("c", 1_794_000_000), unused("c", 1_794_000_000))
            let found = try await database.withRollback {
                connection throws(ISO.`9075`.Error) -> ([Census.Coverage?], [Census.Conformances?], [Census.Unused?]) in
                var seen: ([Census.Coverage?], [Census.Conformances?], [Census.Unused?]) = ([], [], [])
                for (coverage, conformances, unused) in [first, later, earlier] {
                    _ = try Census.Store<Database>.record(coverage, on: connection)
                    _ = try Census.Store<Database>.record(conformances, on: connection)
                    _ = try Census.Store<Database>.record(unused, on: connection)
                    seen.0.append(try Census.Store<Database>.coverage(repository: "rule-codes/box", on: connection))
                    seen.1.append(try Census.Store<Database>.conformances(repository: "rule-codes/box", on: connection))
                    seen.2.append(try Census.Store<Database>.unused(repository: "rule-codes/box", on: connection))
                }
                return seen
            }
            let asked: [Census.Coverage?] = [first.0, later.0, later.0].map { held in
                Census.Coverage(
                    repository: "rule-codes/box",
                    head: held.head,
                    platform: held.platform,
                    run: held.run,
                    at: held.at,
                    state: held.state,
                    lines: held.lines,
                    executedLines: held.executedLines,
                    passed: held.passed,
                    functions: held.functions
                )
            }
            let answered: [Census.Conformances?] = [first.1, later.1, later.1].map { held in
                Census.Conformances(
                    repository: "rule-codes/box",
                    head: held.head,
                    platform: held.platform,
                    run: held.run,
                    at: held.at,
                    state: held.state,
                    types: held.types,
                    answers: held.answers
                )
            }
            let listed: [Census.Unused?] = [first.2, later.2, later.2].map { held in
                Census.Unused(
                    repository: "rule-codes/box",
                    head: held.head,
                    platform: held.platform,
                    run: held.run,
                    at: held.at,
                    dependents: held.dependents,
                    symbols: held.symbols
                )
            }
            let holds = found.0 == asked && found.1 == answered && found.2 == listed
            let expected = "\(asked) \(answered) \(listed)"
            let law =
                "a repository's coverage, conformances and unused names are the latest recorded, each row in the order given; an earlier one recorded after it is not kept, and a repository is found in any case, named as asked"
            return holds ? [] : [.init(law: law, expected: expected, actual: "\(found)")]
        }
    }
#endif
