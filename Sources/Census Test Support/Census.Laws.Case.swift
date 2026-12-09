#if Store && Rules
    public import Cardinal
    public import Census
    import Census_Rules
    import Census_Store
    public import ISO_9075_Call_Level_Interface
    import Tagged
    import Git
    import GitHub
    import Package
    import Package_Manager_Model
    import Path
    import Text
    import Time
    import Version

    extension Census.Laws {
        /// One thing the rules must answer over one invented fleet, on any engine.
        public struct Case: Sendable {
            public let law: String
            public let reading: Census.Run.Reading
            /// Where repositories are held, as `census place` would list them, when the law says so.
            public let placements: [Census.Placement]
            /// The rules asked.
            public let rules: [Census.Rule]
            public let expected: [Census.Finding]
            /// Whether the findings must come in the order given, or only be the same findings.
            public let ordered: Bool
            /// How many packages the store must hold after the fleet is ingested, where the law says so.
            public let packages: Cardinal?
            /// The kind packages the fleet must hold and where each must stand, where the law says so.
            public let kinds: [Census.Kind]?

            public init(
                _ law: String,
                _ reading: Census.Run.Reading,
                placing placements: [Census.Placement] = [],
                asking rules: [Census.Rule] = Census.Rule.allCases,
                finds expected: [Census.Finding],
                ordered: Bool = true,
                packages: Cardinal? = nil,
                kinds: [Census.Kind]? = nil
            ) {
                self.law = law
                self.reading = reading
                self.placements = placements
                self.rules = rules
                self.expected = expected
                self.ordered = ordered
                self.packages = packages
                self.kinds = kinds
            }
        }
    }

    extension Census.Laws.Case: CustomStringConvertible {
        public var description: String { law }
    }

    extension Census.Laws {
        /// What `case` shows `database` breaking; nothing when it keeps the law. The schema must be installed. The fleet
        /// is ingested, its placements listed, and the rules asked in one write that is rolled back, so the database
        /// keeps no row of it and every case runs on the same database.
        public static func violations<Database: ISO.`9075`.Database>(
            of case: Case,
            on database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            let (reading, rules, placements) = (`case`.reading, `case`.rules, `case`.placements)
            let (findings, packages, kinds) = try await database.withRollback { connection throws(ISO.`9075`.Error) in
                let ingestion = try Census.Store<Database>.ingest(reading, on: connection)
                if !placements.isEmpty {
                    let owners = placements.map(\.repository.owner).reduce(into: [GitHub.Owner.Login]()) { owners, owner in
                        if !owners.contains(owner) { owners.append(owner) }
                    }
                    _ = try Census.Store<Database>.place(.init(owners: owners, placements: placements, at: reading.at), on: connection)
                }
                return (
                    try Census.Rules<Database>.findings(of: rules, in: ingestion.run, on: connection),
                    try Census.Store<Database>.tally(on: connection).packages,
                    try Census.Rules<Database>.kinds(in: ingestion.run, on: connection)
                )
            }
            var violations: [Violation] = []
            let same = `case`.ordered ? findings == `case`.expected : Set(findings) == Set(`case`.expected)
            if !same || findings.count != `case`.expected.count {
                violations.append(.init(law: `case`.law, expected: "\(`case`.expected)", actual: "\(findings)"))
            }
            if let expected = `case`.packages, packages != expected {
                violations.append(.init(law: "\(`case`.law): packages stored", expected: "\(expected)", actual: "\(packages)"))
            }
            if let expected = `case`.kinds, kinds != expected {
                violations.append(.init(law: "\(`case`.law): kinds", expected: "\(expected)", actual: "\(kinds)"))
            }
            return violations
        }
    }

    extension Census.Laws.Case {
        /// Every law of the rules, each over an invented fleet of its own. What a law expects is said in any order: it is
        /// asked in the order the rules give, each rule's findings in the rule's own order, and the kinds by package and
        /// then by parent.
        public static var all: [Self] {
            (fleets + nesting + shapes + edges + duplicates + glue + kinds + manifests + placement + spelling + classes
                + [order] + privacy).map(\.normalized)
                + traits
        }

        /// The case with what it expects in the order the rules answer in.
        var normalized: Self {
            func precedes(_ first: Census.Package.ID, _ second: Census.Package.ID) -> Bool {
                first.underlying.utf8.lexicographicallyPrecedes(second.underlying.utf8)
            }
            return .init(
                law,
                reading,
                placing: placements,
                asking: rules,
                finds: ordered ? rules.flatMap { rule in Census.Rule.ordered(expected.filter { $0.rule == rule }) } : expected,
                ordered: ordered,
                packages: packages,
                kinds: kinds?.sorted { $0.package == $1.package ? precedes($0.parent, $1.parent) : precedes($0.package, $1.package) }
            )
        }

        /// Two atoms whose paths a language's collation orders one way and their bytes the other: a hyphen counts.
        static var order: Self {
            var reading = Census.Run.Reading.sound
            reading.revisions += [
                Census.Laws.library(.atom, "ab", products: ["AB"], targets: ["AB"], types: ["AB", "Gamma.Delta"]),
                Census.Laws.library(.atom, "a-c", products: ["A C"], targets: ["A C"], types: ["AC", "Gamma.Delta"]),
            ]
            return .init(
                "findings come in the order of their bytes, whatever collation the database was made with",
                reading,
                finds: [
                    .init(rule: .duplicatePath, package: Census.Laws.package("a-c"), detail: "Gamma.Delta"),
                    .init(rule: .duplicatePath, package: Census.Laws.package("ab"), detail: "Gamma.Delta"),
                ]
            )
        }

        /// The two invented fleets, rule by rule.
        static var fleets: [Self] {
            Census.Rule.allCases.map { rule in
                .init(
                    "a rule finds nothing in the sound fleet: \(rule.rawValue)",
                    .sound,
                    placing: Census.Run.Reading.Sound.placements,
                    asking: [rule],
                    finds: []
                )
            }
                + Census.Rule.allCases.map { rule in
                    .init(
                        "a rule finds what breaks it in the unsound fleet: \(rule.rawValue)",
                        .unsound,
                        placing: Census.Run.Reading.Unsound.placements,
                        asking: [rule],
                        finds: Census.Run.Reading.Unsound.findings.filter { $0.rule == rule }
                    )
                }
        }

        /// Who is placed: a library of a library's class, by the class its own revision states.
        static var classes: [Self] {
            var outside = Census.Run.Reading.unsound
            outside.revisions.removeAll { $0.revision.repository.id != Census.Repository.ID(Census.Laws.package("alpha").underlying) }

            var twice = Census.Run.Reading.unsound
            twice.revisions.removeAll { $0.revision.repository.id == Census.Repository.ID(Census.Laws.package("alpha-beta").underlying) }
            twice.revisions[1].declarations.append(
                .init(
                    package: Census.Laws.package("gamma"),
                    target: "Gamma",
                    path: "Alpha.Beta",
                    condition: "os(Linux)",
                    file: "Sources/Gamma/Alpha.Beta+Linux.swift"
                )
            )

            var product = Census.Run.Reading.unsound
            product.revisions[1].class = .product

            let libraries = Census.Repository.Class.libraries
            let downstream = Census.Repository.Class.downstream
            let unjudged: [Census.Repository.Class] = [.control, .fork, .house, .statute, Census.Repository.Class.none]
            let libraryRules: [Census.Rule] = [
                .packageCycle, .duplicatePath, .kindPackage, .gluePackage, .unreadManifest, .classPlacement,
            ]
            return [
                .init(
                    "a dependency on a repository outside the run is no finding",
                    outside,
                    asking: [.packageCycle, .classPlacement],
                    finds: []
                ),
                .init("a path declared twice in one package is no duplicate", twice, asking: [.duplicatePath], finds: []),
                .init(
                    "a dependency on a repository that is no library is no finding",
                    product,
                    asking: [.packageCycle],
                    finds: []
                ),
                .init(
                    "a repository that states no class is not judged",
                    fleet(class: nil),
                    finds: [],
                    packages: 9
                ),
                .init(
                    "a repository takes the class census's inventory states of it, whatever it was read with",
                    fleet(class: nil),
                    placing: [.init(repository: Census.Laws.slug("omega"), visibility: .public, archived: false, statement: .init(class: .atom))],
                    finds: judged(Census.Laws.package("omega")),
                    ordered: false
                ),
            ]
                + libraries.map { stated in
                    .init(
                        "a library is judged by the class it states, in any organization: \(stated)",
                        fleet(with: "invented", class: stated),
                        finds: judged("invented/omega"),
                        ordered: false
                    )
                }
                + unjudged.map { stated in
                    .init(
                        "a repository of another class is stored and not judged: \(stated)",
                        fleet(class: stated),
                        finds: [],
                        packages: 9
                    )
                }
                + downstream.map { stated in
                    .init(
                        "a downstream repository is not judged by library rules: \(stated)",
                        fleet(class: stated),
                        asking: libraryRules,
                        finds: [],
                        packages: 9
                    )
                }
                + downstream.map { stated in
                    .init(
                        "a downstream repository shadowing a library path is judged by duplicate downstream: \(stated)",
                        fleet(class: stated),
                        asking: [.duplicateDownstream],
                        finds: [
                            .init(
                                rule: .duplicateDownstream,
                                package: Census.Laws.package("omega"),
                                detail: "Alpha.Beta (declared in \(Census.Laws.package("alpha-beta")))"
                            )
                        ],
                        packages: 9
                    )
                }
        }

        /// What `private dependency` finds: a package of a public repository that names a repository held as not public.
        static var privacy: [Self] {
            func held(_ repository: GitHub.Repository.Slug, _ visibility: GitHub.Repository.Visibility) -> Census.Placement {
                .init(repository: repository, visibility: visibility, archived: false, statement: .init(class: .atom))
            }
            func held(_ words: String, _ visibility: GitHub.Repository.Visibility) -> Census.Placement {
                held(Census.Laws.slug(words), visibility)
            }
            let secret = GitHub.Repository.Slug(owner: Census.Laws.organization, name: "Secret")
            let nu = invented(.atom, "nu", takes: [secret])
            var tested = invented(.atom, "xi")
            tested.dependencies.append(
                .init(package: Census.Laws.package("xi"), identity: "secret", location: "https://github.com/rule-codes/secret.git")
            )
            tested.requirements.append(.init(package: Census.Laws.package("xi"), target: "Xi Tests", name: "Secret", provider: "secret"))
            let product = Census.Revision.Facts.invented(
                organization: "invented",
                name: "pi",
                class: .product,
                dependencies: [secret],
                products: ["Pi"],
                targets: ["Pi"],
                types: []
            )
            let reading = fleet([nu, tested, product, invented(.atom, "omicron", takes: [Census.Laws.slug("nu")])])
            let placements = [
                held("nu", .public), held("xi", .public), held("omicron", .public), held(secret, .private),
                .init(repository: .init(owner: "invented", name: "pi"), visibility: .public, archived: false, statement: .init(class: .product)),
            ]
            return [
                .init(
                    """
                    a public package that names a private repository is found, also when only its tests take it and in a \
                    repository of any class, and a repository is named as GitHub compares names; one that names a public \
                    repository is not
                    """,
                    reading,
                    placing: placements,
                    asking: [.privateDependency],
                    finds: [
                        .init(rule: .privateDependency, package: "invented/pi", detail: "rule-codes/secret"),
                        .init(rule: .privateDependency, package: Census.Laws.package("nu"), detail: "rule-codes/secret"),
                        .init(rule: .privateDependency, package: Census.Laws.package("xi"), detail: "rule-codes/secret"),
                    ]
                ),
                .init(
                    "an internal repository is no public one either",
                    reading,
                    placing: placements.filter { $0.repository != secret } + [held(secret, .internal)],
                    asking: [.privateDependency],
                    finds: [
                        .init(rule: .privateDependency, package: "invented/pi", detail: "rule-codes/secret"),
                        .init(rule: .privateDependency, package: Census.Laws.package("nu"), detail: "rule-codes/secret"),
                        .init(rule: .privateDependency, package: Census.Laws.package("xi"), detail: "rule-codes/secret"),
                    ]
                ),
                .init(
                    "a private package may name a private repository, and one census place did not list is not asked",
                    reading,
                    placing: [held("nu", .private), held(secret, .private)],
                    asking: [.privateDependency],
                    finds: []
                ),
                .init(
                    "a run without placements finds no private dependency",
                    reading,
                    asking: [.privateDependency],
                    finds: []
                ),
            ]
        }

        /// A nested package is judged for what it takes, and a test fixture never.
        static var nesting: [Self] {
            let nested: Census.Package.ID = .init("\(Census.Laws.package("alpha"))/Benchmarks")
            let fixtures: [Census.Package.ID] = [
                .init("\(Census.Laws.package("alpha"))/Tests/Fixtures/Nested"), .init("\(Census.Laws.package("alpha"))/Tests"),
                .init("\(Census.Laws.package("alpha"))/Examples/Tests/Nested"),
            ]
            let placements: [Census.Placement] = [
                .init(repository: Census.Laws.slug("alpha"), visibility: .public, archived: false, statement: .init(class: .atom)),
                .init(repository: Census.Laws.slug("gamma"), visibility: .private, archived: false, statement: .init(class: .composition)),
            ]
            return [
                .init(
                    "a nested package is judged for what it depends on, by no naming rule, and makes no package cycle",
                    fleet(nesting: nested),
                    placing: placements,
                    finds: [.init(rule: .privateDependency, package: nested, detail: Census.Laws.package("gamma").underlying)]
                )
            ]
                + fixtures.map { path in
                    .init("a test fixture is never judged: \(path.underlying)", fleet(nesting: path), placing: placements, finds: [])
                }
        }

        /// What the decided shapes come to.
        static var shapes: [Self] {
            var specification = Census.Run.Reading.sound
            specification.revisions += [
                Census.Laws.library(
                    .standard,
                    "sigma",
                    products: ["Sigma", "Sigma Grid", "Sigma Dublin Core"],
                    targets: ["Sigma", "Sigma Grid", "Sigma Dublin Core"],
                    types: ["Sigma"]
                ),
                Census.Laws.library(
                    .standard,
                    "sigma-tau",
                    dependencies: [Census.Laws.slug("sigma")],
                    products: ["Sigma Tau"],
                    targets: ["Sigma Tau"],
                    types: ["Sigma.Tau"]
                ),
            ]
            var hoisted = Census.Run.Reading.sound
            var nu = Census.Laws.library(
                .atom,
                "alpha-nu",
                dependencies: [Census.Laws.slug("alpha")],
                products: ["Alpha Nu"],
                targets: ["Alpha Nu"],
                types: ["__AlphaNu"]
            )
            nu.declarations.append(
                .init(
                    package: Census.Laws.package("alpha-nu"),
                    target: "Alpha Nu",
                    path: "Alpha.Nu",
                    kind: .typealias,
                    aliased: "__AlphaNu",
                    file: "Sources/Alpha Nu/Alpha.Nu.swift"
                )
            )
            hoisted.revisions.append(nu)
            let folding = Census.Kind(package: Census.Laws.package("alpha-nu"), parent: Census.Laws.package("alpha"), standing: .fold, round: 1)
            return [
                .init(
                    "a type declared beside its namespace and named into it by a typealias is a kind at the path the typealias names",
                    hoisted,
                    finds: [.init(rule: .kindPackage, package: folding.package, detail: folding.parent.underlying)],
                    kinds: Census.Run.Reading.Sound.kinds + [folding]
                ),
                .init(
                    "a kind is a package of its own when its parent cannot take its dependencies: one reaches the parent, or the parent is an atom and one is not",
                    .sound,
                    asking: [.kindPackage],
                    finds: [],
                    kinds: Census.Run.Reading.Sound.kinds
                ),
                .init(
                    "a kind that could be a part of its parent is found, and one that could not is only listed",
                    .unsound,
                    asking: [.kindPackage],
                    finds: Census.Run.Reading.Unsound.findings.filter { $0.rule == .kindPackage },
                    kinds: Census.Run.Reading.Unsound.kinds
                ),
                .init(
                    "a specification is no kind of another",
                    specification,
                    finds: [],
                    kinds: Census.Run.Reading.Sound.kinds
                ),
            ]
        }

        /// What an edge is: a regular target that takes a product, with a trait or without. No edge is judged for which
        /// way it points: an atom that takes a standard or a composition makes no finding.
        static var edges: [Self] {
            let up = invented(.atom, "nu", takes: [Census.Laws.slug("omicron")])
            let level = invented(.atom, "pi", takes: [Census.Laws.slug("xi")])
            var tested = invented(.atom, "rho", targets: ["Rho", "Rho Test Support"])
            tested.dependencies.append(
                .init(package: Census.Laws.package("rho"), identity: .init(Census.Laws.identity("sigma")), location: "https://github.com/\(Census.Laws.slug("sigma")).git")
            )
            tested.requirements += [
                .init(package: Census.Laws.package("rho"), target: "Rho Tests", name: "Sigma", provider: .init(Census.Laws.identity("sigma"))),
                .init(package: Census.Laws.package("rho"), target: "Rho Test Support", name: "Sigma", provider: .init(Census.Laws.identity("sigma"))),
            ]
            var gated = invented(.atom, "tau", takes: [Census.Laws.slug("upsilon")])
            gated.gate(.init(Census.Laws.identity("upsilon")))
            let cycle = fleet(
                [
                    up, level, tested, gated,
                    invented(.standard, "omicron"),
                    invented(.atom, "xi"),
                    invented(.composition, "sigma", takes: [Census.Laws.slug("rho")]),
                    invented(.composition, "upsilon", takes: [Census.Laws.slug("tau")]),
                    invented(.atom, "phi", takes: [Census.Laws.slug("chi")]),
                    invented(.atom, "chi", takes: [Census.Laws.slug("phi")]),
                ]
            )
            return [
                .init(
                    "an edge only a test target or a Test Support target takes is no edge, and a gated edge makes no cycle",
                    cycle,
                    asking: [.packageCycle],
                    finds: [
                        .init(rule: .packageCycle, package: Census.Laws.package("chi"), detail: Census.Laws.package("phi").underlying),
                        .init(rule: .packageCycle, package: Census.Laws.package("phi"), detail: Census.Laws.package("chi").underlying),
                    ]
                ),
            ]
        }

        /// Who a duplicated path falls on, and what a path is.
        static var duplicates: [Self] {
            func declared(
                _ facts: Census.Revision.Facts,
                _ path: Census.Declaration.Path,
                kind: Census.Declaration.Kind = .struct,
                requirements: String = "",
                target: Package::Package.Target.Name? = nil
            ) -> Census.Revision.Facts {
                var facts = facts
                let package = facts.packages[0].id
                let target = target ?? facts.targets[0].name
                facts.declarations.append(
                    .init(
                        package: package,
                        target: target,
                        path: path,
                        kind: kind,
                        isInExtension: !requirements.isEmpty,
                        requirements: requirements,
                        file: .invented("Sources/\(target)/\(path).swift")
                    )
                )
                return facts
            }
            let nu = invented(.atom, "nu", types: ["Nu", "Nu.Value"])
            let xi = invented(.atom, "xi")
            var hidden = invented(.atom, "xi", targets: ["Xi", "Xi Internal"])
            hidden = declared(hidden, "Nu.Value", target: "Xi Internal")
            var reached = hidden
            reached.requirements.append(.init(package: Census.Laws.package("xi"), target: "Xi", kind: .target, name: "Xi Internal"))
            return [
                .init(
                    "a duplicated path falls on the package that does not claim it, and not on the one that does",
                    fleet([nu, declared(xi, "Nu.Value")]),
                    asking: [.duplicatePath],
                    finds: [.init(rule: .duplicatePath, package: Census.Laws.package("xi"), detail: "Nu.Value")]
                ),
                .init(
                    "a top-level type declared by two packages is left to rule codes lint",
                    fleet([nu, declared(declared(xi, "Nu"), "Rho"), declared(invented(.atom, "chi"), "Rho")]),
                    asking: [.duplicatePath],
                    finds: []
                ),
                .init(
                    "a duplicated path that no package claims falls on every package that declares it",
                    fleet([declared(nu, "Rho.Value"), declared(xi, "Rho.Value")]),
                    asking: [.duplicatePath],
                    finds: [
                        .init(rule: .duplicatePath, package: Census.Laws.package("nu"), detail: "Rho.Value"),
                        .init(rule: .duplicatePath, package: Census.Laws.package("xi"), detail: "Rho.Value"),
                    ]
                ),
                .init(
                    "a standard does not claim the path of its concept without `standard`: the path falls on it alone",
                    fleet([nu, invented(.standard, "nu-standard", types: ["Nu", "Nu.Value"])]),
                    asking: [.duplicatePath],
                    finds: [.init(rule: .duplicatePath, package: Census.Laws.package("nu-standard"), detail: "Nu.Value")]
                ),
                .init(
                    "a claim is read from the path's first component: a document under an authority's namespace is claimed by the name that holds the authority",
                    fleet(
                        [
                            declared(invented(.standard, "abc-1234", types: ["ABC"]), "Authority.ABC.1234.Value"),
                            declared(invented(.standard, "authority-abc-1234", types: ["Authority"]), "Authority.ABC.1234.Value"),
                        ]
                    ),
                    asking: [.duplicatePath],
                    finds: [.init(rule: .duplicatePath, package: Census.Laws.package("abc-1234"), detail: "Authority.ABC.1234.Value")]
                ),
                .init(
                    "two types of one path under different requirements are two types, and under the same requirements one",
                    fleet(
                        [
                            declared(nu, "Nu.Rho", requirements: "Tag == Nu"),
                            declared(declared(xi, "Nu.Rho", requirements: "Tag == Xi"), "Nu.Sigma", requirements: "Tag == Nu"),
                            declared(invented(.atom, "chi"), "Nu.Sigma", requirements: "Tag == Nu"),
                        ]
                    ),
                    asking: [.duplicatePath],
                    finds: [
                        .init(rule: .duplicatePath, package: Census.Laws.package("chi"), detail: "Nu.Sigma where Tag == Nu"),
                        .init(rule: .duplicatePath, package: Census.Laws.package("xi"), detail: "Nu.Sigma where Tag == Nu"),
                    ]
                ),
                .init(
                    "a typealias duplicates a type, and a macro is no type",
                    fleet(
                        [
                            declared(nu, "Rho.Value", kind: .macro),
                            declared(declared(xi, "Nu.Value", kind: .typealias), "Rho.Value", kind: .macro),
                        ]
                    ),
                    asking: [.duplicatePath],
                    finds: [.init(rule: .duplicatePath, package: Census.Laws.package("xi"), detail: "Nu.Value")]
                ),
                .init(
                    "a declaration in a target no library product ships is not judged",
                    fleet([nu, hidden]),
                    asking: [.duplicatePath],
                    finds: []
                ),
                .init(
                    "a declaration in a target that a shipped target depends on is judged",
                    fleet([nu, reached]),
                    asking: [.duplicatePath],
                    finds: [.init(rule: .duplicatePath, package: Census.Laws.package("xi"), detail: "Nu.Value")]
                ),
            ]
        }

        /// What a glue package is: public members, and no public type, typealias or macro but enums without cases.
        static var glue: [Self] {
            func joining(_ name: String, _ declarations: [(Census.Declaration.Path, Census.Declaration.Kind)], isStatic: Bool) -> Census.Revision.Facts {
                var facts = invented(.composition, name, takes: [Census.Laws.slug("nu"), Census.Laws.slug("xi")], types: [])
                let (package, target) = (facts.packages[0].id, facts.targets[0].name)
                facts.declarations += declarations.map { path, kind in
                    .init(
                        package: package,
                        target: target,
                        path: path,
                        kind: kind,
                        cases: kind == .enum ? .zero : nil,
                        file: .invented("Sources/\(target)/\(path).swift")
                    )
                }
                let owner: Census.Declaration.Path = declarations.first?.0 ?? "Nu"
                facts.members.append(
                    .init(
                        package: package,
                        target: target,
                        owner: owner,
                        isInExtension: !isStatic,
                        name: "joined()",
                        isStatic: isStatic,
                        file: .invented("Sources/\(target)/Joined.swift")
                    )
                )
                return facts
            }
            return [
                .init(
                    "a package of extensions alone is glue, as is one of an enum without cases and its static functions; one with a struct or a macro is not",
                    fleet(
                        [
                            invented(.atom, "nu"),
                            invented(.atom, "xi"),
                            joining("nu-xi", [], isStatic: false),
                            joining("xi-nu", [("XiNu", .enum)], isStatic: true),
                            joining("nu-rho", [("NuRho", .struct)], isStatic: false),
                            joining("nu-sigma", [("NuSigma", .macro)], isStatic: false),
                            invented(.composition, "tau", types: []),
                        ]
                    ),
                    asking: [.gluePackage],
                    finds: [
                        .init(rule: .gluePackage, package: Census.Laws.package("nu-xi"), detail: "nuxi"),
                        .init(rule: .gluePackage, package: Census.Laws.package("xi-nu"), detail: "xinu"),
                    ]
                ),
                .init(
                    """
                    a library of class extensions is glue by design: neither glue package nor class placement asks it, the \
                    same package of class composition is asked by both, and a package that takes it is judged as before
                    """,
                    fleet(
                        [
                            invented(.atom, "nu"),
                            invented(.atom, "xi"),
                            joining("nu-xi", [], isStatic: false),
                            extended(joining("xi-nu", [], isStatic: false)),
                            invented(.atom, "zeta", takes: [Census.Laws.slug("xi-nu")]),
                        ]
                    ),
                    asking: [.gluePackage, .classPlacement],
                    finds: [
                        .init(rule: .gluePackage, package: Census.Laws.package("nu-xi"), detail: "nuxi"),
                        .init(rule: .classPlacement, package: Census.Laws.package("nu-xi"), detail: "atom"),
                    ],
                    ordered: false
                ),
            ]
        }

        /// `facts` as a library that states the class `extensions`.
        static func extended(_ facts: Census.Revision.Facts) -> Census.Revision.Facts {
            var facts = facts
            facts.class = .extensions
            return facts
        }

        /// How kinds fold, round by round, and why one cannot.
        static var kinds: [Self] {
            let phi = invented(.atom, "phi")
            func kind(_ name: String, _ path: Census.Declaration.Path, takes: [GitHub.Repository.Slug] = []) -> Census.Revision.Facts {
                invented(.atom, name, takes: [Census.Laws.slug("phi")] + takes, types: [path])
            }
            var sheltered = kind("phi-chi", "Phi.Chi")
            sheltered.gate(.init(Census.Laws.identity("phi")))
            var gated = kind("phi-omega", "Phi.Omega", takes: [Census.Laws.slug("upsilon")])
            gated.gate(.init(Census.Laws.identity("upsilon")))
            return [
                .init(
                    "a kind folds in round 1, and one that takes a sibling kind folds in the round after it",
                    fleet([phi, kind("phi-sigma", "Phi.Sigma", takes: [Census.Laws.slug("phi-tau")]), kind("phi-tau", "Phi.Tau")]),
                    asking: [.kindPackage],
                    finds: [
                        .init(rule: .kindPackage, package: Census.Laws.package("phi-sigma"), detail: Census.Laws.package("phi").underlying),
                        .init(rule: .kindPackage, package: Census.Laws.package("phi-tau"), detail: Census.Laws.package("phi").underlying),
                    ],
                    kinds: [
                        .init(package: Census.Laws.package("phi-sigma"), parent: Census.Laws.package("phi"), standing: .fold, round: 2),
                        .init(package: Census.Laws.package("phi-tau"), parent: Census.Laws.package("phi"), standing: .fold, round: 1),
                    ]
                ),
                .init(
                    "of two kinds that would each fold alone, the one that folds first leaves the other on a cycle",
                    fleet(
                        [
                            phi, sheltered, kind("phi-psi", "Phi.Psi", takes: [Census.Laws.slug("upsilon")]),
                            invented(.atom, "upsilon", takes: [Census.Laws.slug("phi-chi")]),
                        ]
                    ),
                    asking: [.kindPackage],
                    finds: [.init(rule: .kindPackage, package: Census.Laws.package("phi-chi"), detail: Census.Laws.package("phi").underlying)],
                    kinds: [
                        .init(package: Census.Laws.package("phi-chi"), parent: Census.Laws.package("phi"), standing: .fold, round: 1),
                        .init(package: Census.Laws.package("phi-psi"), parent: Census.Laws.package("phi"), standing: .cycle),
                    ]
                ),
                .init(
                    "a kind of an atom that takes a library that is no atom stands on class, and a gated edge does not keep a kind from folding",
                    fleet(
                        [
                            phi, gated, kind("phi-rho", "Phi.Rho", takes: [Census.Laws.slug("omicron")]),
                            invented(.standard, "omicron"),
                            invented(.atom, "upsilon", takes: [Census.Laws.slug("phi")]),
                        ]
                    ),
                    asking: [.kindPackage],
                    finds: [.init(rule: .kindPackage, package: Census.Laws.package("phi-omega"), detail: Census.Laws.package("phi").underlying)],
                    kinds: [
                        .init(package: Census.Laws.package("phi-omega"), parent: Census.Laws.package("phi"), standing: .fold, round: 1),
                        .init(package: Census.Laws.package("phi-rho"), parent: Census.Laws.package("phi"), standing: .class),
                    ]
                ),
            ]
        }

        /// A manifest of a library that does not evaluate, and one that is a test fixture.
        static var manifests: [Self] {
            var nu = invented(.atom, "nu")
            nu.failures += [
                .init(package: .init("\(Census.Laws.package("nu"))/Examples"), reason: "invented: no manifest"),
                .init(package: .init("\(Census.Laws.package("nu"))/Tests/Fixture"), reason: "invented: a fixture"),
            ]
            return [
                .init(
                    "a manifest of a library that does not evaluate is found, and one under Tests is not",
                    fleet([nu]),
                    asking: [.unreadManifest],
                    finds: [.init(rule: .unreadManifest, package: .init("\(Census.Laws.package("nu"))/Examples"), detail: "invented: no manifest")]
                )
            ]
        }

        /// What keeps a composition a composition, and what does not.
        static var placement: [Self] {
            func composition(_ name: String, takes: [GitHub.Repository.Slug] = [], targets: [Package::Package.Target.Name]? = nil) -> Census.Revision.Facts {
                invented(.composition, name, takes: [Census.Laws.slug("nu")] + takes, targets: targets)
            }
            func importing(_ module: String, in target: Package::Package.Target.Name, _ facts: Census.Revision.Facts) -> Census.Revision.Facts {
                var facts = facts
                facts.imports.append(.init(package: facts.packages[0].id, target: target, module: module))
                return facts
            }
            var gated = composition("pi", takes: [Census.Laws.slug("xi")])
            gated.gate(.init(Census.Laws.identity("xi")))
            var macro = composition("rho")
            let package = macro.packages[0].id
            macro.dependencies.append(.init(package: package, identity: "swift-syntax", location: "https://github.com/swiftlang/swift-syntax.git"))
            macro.targets.append(.init(package: package, name: "Rho Macros", kind: .macro, path: .invented("Sources/Rho Macros")))
            macro.requirements.append(.init(package: package, target: "Rho Macros", name: "SwiftSyntax", provider: "swift-syntax"))
            var beside = composition("tau", targets: ["Tau", "Tau Metal"])
            beside.products.append(.init(package: beside.packages[0].id, name: "Tau Metal", targets: ["Tau Metal"]))
            var parts = composition("phi", targets: ["Phi Metal"])
            parts.products = [.init(package: parts.packages[0].id, name: "Phi Metal", targets: ["Phi Metal"])]
            var support = composition("omega", targets: ["Omega", "Omega Test Support"])
            support.dependencies.append(.init(package: support.packages[0].id, identity: "outside", location: "https://github.com/invented/outside.git"))
            support.requirements.append(.init(package: support.packages[0].id, target: "Omega Test Support", name: "Outside", provider: "outside"))
            var named = composition("kappa")
            named.requirements.append(.init(package: named.packages[0].id, target: "Kappa", name: "Kernel", provider: .init(Census.Laws.identity("nu"))))
            var unshipped = composition("lambda")
            unshipped.products = []
            return [
                .init(
                    """
                    what only a Test Support target takes, a framework a test target imports, and an import of a module \
                    the target takes under a framework's name keep no composition a composition; one that ships no target is not \
                    asked
                    """,
                    fleet(
                        [
                            invented(.atom, "nu"),
                            support,
                            importing("AppKit", in: "Iota Tests", composition("iota")),
                            importing("Kernel", in: "Kappa", named),
                            unshipped,
                        ]
                    ),
                    asking: [.classPlacement],
                    finds: [
                        .init(rule: .classPlacement, package: Census.Laws.package("iota"), detail: "atom"),
                        .init(rule: .classPlacement, package: Census.Laws.package("kappa"), detail: "atom"),
                        .init(rule: .classPlacement, package: Census.Laws.package("omega"), detail: "atom"),
                    ]
                ),
                .init(
                    """
                    a composition that takes atoms alone could be an atom, also when only a macro target takes an outside \
                    package or only a target beside its primary target imports a platform framework; one that takes a \
                    standard, gated or not, or an outside package, or whose own model imports a platform framework, is not
                    """,
                    fleet(
                        [
                            invented(.atom, "nu"),
                            invented(.standard, "xi"),
                            composition("omicron"),
                            gated,
                            macro,
                            composition("sigma", takes: [.init(owner: "invented", name: "outside")]),
                            importing("Metal", in: "Tau Metal", beside),
                            importing("AppKit", in: "Upsilon", composition("upsilon")),
                            importing("Metal", in: "Phi Metal", parts),
                            importing("Foundation", in: "Chi", composition("chi")),
                            composition("psi", takes: [Census.Laws.slug("xi")]),
                        ]
                    ),
                    asking: [.classPlacement],
                    finds: [
                        .init(rule: .classPlacement, package: Census.Laws.package("chi"), detail: "atom"),
                        .init(rule: .classPlacement, package: Census.Laws.package("omicron"), detail: "atom"),
                        .init(rule: .classPlacement, package: Census.Laws.package("rho"), detail: "atom"),
                        .init(rule: .classPlacement, package: Census.Laws.package("tau"), detail: "atom"),
                    ]
                ),
            ]
        }

        /// What engines would read apart: the case of a name. A target's name is compared byte for byte, and a
        /// dependency's URL names its repository in any case.
        static var spelling: [Self] {
            var nu = invented(.atom, "nu", targets: ["Nu", "Nu test support", "Nu core"])
            nu.products.append(.init(package: Census.Laws.package("nu"), name: "Nu test support", targets: ["Nu test support"]))
            nu.declarations.append(
                .init(package: Census.Laws.package("nu"), target: "Nu test support", path: "Xi.Value", file: "Sources/Nu test support/Xi.swift")
            )
            var pi = invented(.composition, "pi")
            pi.dependencies.append(
                .init(
                    package: Census.Laws.package("pi"),
                    identity: .init(Census.Laws.identity("omicron")),
                    location: "https://github.com/\(Census.Laws.slug("omicron").description.uppercased()).git"
                )
            )
            pi.requirements.append(.init(package: Census.Laws.package("pi"), target: "Pi", name: "Omicron", provider: .init(Census.Laws.identity("omicron"))))
            return [
                .init(
                    "a target named in another case is no Test Support target",
                    fleet([nu, invented(.atom, "xi", types: ["Xi", "Xi.Value"])]),
                    asking: [.duplicatePath],
                    finds: [.init(rule: .duplicatePath, package: Census.Laws.package("nu"), detail: "Xi.Value")]
                ),
                .init(
                    "a dependency's URL names its repository whatever the case it is written in",
                    fleet([pi, invented(.atom, "omicron")]),
                    asking: [.classPlacement],
                    finds: [.init(rule: .classPlacement, package: Census.Laws.package("pi"), detail: "atom")]
                ),
            ]
        }

        /// An invented library `words` of `class`, with one product and one target named for it, that takes each of
        /// `takes` from its first target and declares each of `types` there; by default the type its name claims.
        static func invented(
            _ class: Census.Repository.Class,
            _ words: String,
            takes: [GitHub.Repository.Slug] = [],
            targets: [Package::Package.Target.Name]? = nil,
            types: [Census.Declaration.Path]? = nil
        ) -> Census.Revision.Facts {
            let capitalized = words.split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }
            let primary = Package::Package.Target.Name(capitalized.joined(separator: " "))
            return Census.Laws.library(
                `class`,
                words,
                dependencies: takes,
                products: [.init(primary.underlying)],
                targets: targets ?? [primary],
                types: types ?? [.init([capitalized.joined()])]
            )
        }

        /// A run of `revisions` alone.
        static func fleet(_ revisions: [Census.Revision.Facts]) -> Census.Run.Reading {
            .init(name: "invented", at: .init(secondsSinceUnixEpoch: 1_795_000_000), revisions: revisions)
        }

        /// The sound fleet and one more repository, `<organization>/omega`, that does what a rule forbids a library: it
        /// declares a path alpha-beta claims. It takes a composition, so it is no atom a composition could be.
        static func fleet(
            with organization: GitHub.Owner.Login = Census.Laws.organization,
            class: Census.Repository.Class?
        ) -> Census.Run.Reading {
            var reading = Census.Run.Reading.sound
            let offender = Census.Revision.Facts.invented(
                organization: organization,
                name: "omega",
                class: `class`,
                dependencies: [Census.Laws.slug("gamma")],
                products: ["Omega Core"],
                targets: ["Omega Core"],
                types: ["Alpha.Beta"]
            )
            reading.revisions.append(offender)
            return reading
        }

        /// What the rules find when the offender of ``fleet(with:class:)`` is judged.
        static func judged(_ package: Census.Package.ID) -> [Census.Finding] {
            [.init(rule: .duplicatePath, package: package, detail: "Alpha.Beta")]
        }

        /// The sound fleet with one more package in its atom, at `path`: it does everything a rule forbids.
        static func fleet(nesting path: Census.Package.ID) -> Census.Run.Reading {
            var reading = Census.Run.Reading.sound
            reading.revisions[0].hold(
                .init(id: path, name: "Nested", isNested: true, tools: .init(major: 6, minor: 4, patch: 0)),
                dependencies: [Census.Laws.slug("gamma")],
                products: ["Nested Core"],
                targets: ["Nested Core"],
                types: ["Alpha.Beta"]
            )
            return reading
        }
    }

    extension Census.Laws.Case {
        /// The trait rules over the three cases of rule-codes/Issues#104, each before its fix and after: a product
        /// behind `Either` of a router, one behind `HTTP` of an MCP server, and `Glob` of posix, re-exported by its
        /// kernel product.
        static var traits: [Self] {
            let router = Census.Revision.Facts.library("router", targets: ["Router", "Router Reply"], gated: ["Router Reply": ["Either"]])
            let mcp = Census.Revision.Facts.library("mcp", targets: ["MCP Server", "MCP Server HTTP"], gated: ["MCP Server HTTP": ["HTTP"]])
            var posix = Census.Revision.Facts.library(
                "posix",
                targets: ["POSIX Kernel", "POSIX Kernel Glob"],
                products: ["POSIX Kernel"],
                gated: ["POSIX Kernel Glob": ["Glob"]]
            )
            let exported = Census.Import(package: posix.packages[0].id, target: "POSIX Kernel", module: "POSIX_Kernel_Glob", isExported: true)
            posix.imports.append(exported)
            var unexported = posix
            unexported.imports.removeAll { $0 == exported }
            var defaulted = router
            defaulted.traits.append(.init(package: defaulted.packages[0].id, name: "default", enables: ["Either"]))

            func site(_ name: GitHub.Repository.Name, takes product: String, of provider: Census.Revision.Facts, asking traits: [String]) -> Census.Revision.Facts {
                Census.Revision.Facts.consumer(name, takes: product, of: provider, asking: traits)
            }
            func fleet(_ revisions: [Census.Revision.Facts]) -> Census.Run.Reading {
                .init(name: "invented", at: .init(secondsSinceUnixEpoch: 1_795_000_000), revisions: revisions)
            }
            var conditioned = unexported
            conditioned.requirements.append(
                .init(package: conditioned.packages[0].id, target: "POSIX Kernel", name: "Loader", provider: "loader", traits: ["Glob"])
            )
            let both: [Census.Rule] = [.unnamedTrait, .unneededTrait]
            return [
                .init(
                    "a manifest that takes a product behind a trait and does not ask for it is found",
                    fleet([router, site("site", takes: "Router Reply", of: router, asking: ["default"])]),
                    asking: both,
                    finds: [.init(rule: .unnamedTrait, package: "rule-codes/site", detail: "router: Either for Router Reply")]
                ),
                .init(
                    "a manifest that asks for the trait of a product it takes is not found",
                    fleet([router, site("site", takes: "Router Reply", of: router, asking: ["default", "Either"])]),
                    asking: both,
                    finds: []
                ),
                .init(
                    "a manifest whose default traits enable the trait is not found",
                    fleet([defaulted, site("site", takes: "Router Reply", of: defaulted, asking: ["default"])]),
                    asking: both,
                    finds: []
                ),
                .init(
                    "an MCP server's product behind HTTP needs HTTP",
                    fleet([mcp, site("client", takes: "MCP Server HTTP", of: mcp, asking: ["default"])]),
                    asking: both,
                    finds: [.init(rule: .unnamedTrait, package: "rule-codes/client", detail: "mcp: HTTP for MCP Server HTTP")]
                ),
                .init(
                    "an MCP server's product behind HTTP, asked with HTTP, is not found",
                    fleet([mcp, site("client", takes: "MCP Server HTTP", of: mcp, asking: ["HTTP"])]),
                    asking: both,
                    finds: []
                ),
                .init(
                    "a trait that gates only what a product re-exports is needed by who asks for it, and not required",
                    fleet([posix, site("kernel", takes: "POSIX Kernel", of: posix, asking: ["default", "Glob"])]),
                    asking: both,
                    finds: []
                ),
                .init(
                    "a trait that gates nothing a manifest takes is not needed",
                    fleet([unexported, site("kernel", takes: "POSIX Kernel", of: unexported, asking: ["default", "Glob"])]),
                    asking: both,
                    finds: [.init(rule: .unneededTrait, package: "rule-codes/kernel", detail: "posix: Glob")]
                ),
                .init(
                    "a trait that conditions a product dependency of a target a manifest takes is needed",
                    fleet([conditioned, site("kernel", takes: "POSIX Kernel", of: conditioned, asking: ["default", "Glob"])]),
                    asking: both,
                    finds: []
                ),
                .init(
                    "a trait a package below asks of the same dependency is needed: one build turns it on",
                    fleet([
                        unexported,
                        site("kernel", takes: "POSIX Kernel", of: unexported, asking: ["default", "Glob"]),
                        Census.Revision.Facts.consumer(
                            "file-system",
                            takes: "POSIX Kernel",
                            of: unexported,
                            asking: ["default", "Glob"],
                            above: ["kernel"]
                        ),
                    ]),
                    asking: [.unneededTrait],
                    finds: [.init(rule: .unneededTrait, package: "rule-codes/kernel", detail: "posix: Glob")]
                ),
            ]
        }
    }
#endif
