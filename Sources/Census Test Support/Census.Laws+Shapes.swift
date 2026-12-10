#if Store && Rules
    public import Census
    import Census_Rules
    import Census_Store
    import GitHub
    public import ISO_9075_Call_Level_Interface
    import Package
    import Path
    import Tagged
    import Time

    extension Census.Laws {
        public static func shapes<Database: ISO.`9075`.Database>(
            on database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            func typed(_ words: String, _ target: Package::Package.Target.Name, _ path: Census.Declaration.Path, generics: [String], _ results: [String]) -> Census.Revision.Facts {
                var facts = library(.atom, words, products: [.init(target.underlying)], targets: [target], types: [])
                facts.declarations.append(.init(package: package(words), target: target, path: path, generics: generics, file: "Sources/A.swift"))
                facts.members += results.enumerated().map { index, result in
                    .init(package: package(words), target: target, owner: path, kind: .let, name: "m\(index)", result: result, isStored: true, file: "Sources/A.swift")
                }
                return facts
            }
            func cased(_ words: String, _ target: Package::Package.Target.Name, _ path: Census.Declaration.Path, _ names: [String]) -> Census.Revision.Facts {
                var facts = library(.atom, words, products: [.init(target.underlying)], targets: [target], types: [])
                facts.declarations.append(.init(package: package(words), target: target, path: path, kind: .enum, cases: .init(UInt(names.count)), file: "Sources/A.swift"))
                facts.members += names.map {
                    .init(package: package(words), target: target, owner: path, kind: .case, name: $0, file: "Sources/A.swift")
                }
                return facts
            }
            let long = (0..<600).map { "caseNumber\($0)" }
            let reading = Census.Run.Reading(
                name: "shapes",
                at: .init(secondsSinceUnixEpoch: 1_795_000_000),
                revisions: [
                    typed("pair", "Pair", "Pair", generics: ["First", "Second"], ["First", "Second"]),
                    typed("couple", "Couple", "Couple", generics: ["L", "R"], ["L", "Swift.R"]),
                    typed("swap", "Swap", "Swap", generics: ["L", "R"], ["R", "L"]),
                    typed("wrap", "Wrap", "Wrap", generics: ["L"], ["L"]),
                    typed("pair-copy", "Pair Copy", "Pair", generics: ["A", "B"], ["A", "B"]),
                    cased("side", "Side", "Side", ["left", "right"]),
                    cased("hand", "Hand", "Hand", ["right", "left"]),
                    cased("turn", "Turn", "Turn", ["left", "right", "around"]),
                    cased("long", "Long", "Long", long),
                    cased("lengthy", "Lengthy", "Lengthy", long),
                ]
            )
            let found = try await database.withRollback { connection throws(ISO.`9075`.Error) -> Census.Shape.Rows in
                let ingestion = try Census.Store<Database>.ingest(reading, on: connection)
                return try Census.Rules<Database>.shapes(of: ingestion.run, on: connection)
            }
            let report = found.report(hiding: { _ in false })
            let expected: [Census.Shape] = [
                .init(
                    kind: .struct,
                    text: "$0, $1",
                    types: [
                        .init(repository: "rule-codes/couple", path: "Couple"), .init(repository: "rule-codes/pair", path: "Pair"),
                        .init(repository: "rule-codes/pair-copy", path: "Pair"),
                    ]
                ),
                .init(
                    kind: .enum,
                    text: long.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }.joined(separator: ", "),
                    types: [.init(repository: "rule-codes/lengthy", path: "Lengthy"), .init(repository: "rule-codes/long", path: "Long")]
                ),
                .init(
                    kind: .enum,
                    text: "left, right",
                    types: [.init(repository: "rule-codes/hand", path: "Hand"), .init(repository: "rule-codes/side", path: "Side")]
                ),
            ]
            var violations: [Violation] = []
            let law =
                "types of different repositories share a shape when their stored properties have the same types in order, generic parameters by position, or their cases the same names; one property, another order or another case is another shape"
            if report.shapes != expected { violations.append(.init(law: law, expected: "\(expected)", actual: "\(report.shapes)")) }
            if !report.unread.isEmpty { violations.append(.init(law: "a run read by this reader has no unread repository", expected: "[]", actual: "\(report.unread)")) }
            let hidden = found.report(hiding: { $0 == "rule-codes/pair" || $0 == "rule-codes/pair-copy" || $0 == "rule-codes/side" || $0 == "rule-codes/long" })
            if !hidden.shapes.isEmpty {
                violations.append(.init(law: "a group that hiding leaves with one repository is not shown", expected: "[]", actual: "\(hidden.shapes)"))
            }
            return violations
        }
    }
#endif
