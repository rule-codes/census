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
                asking rules: [Census.Rule] = Census.Rule.allCases,
                finds expected: [Census.Finding],
                ordered: Bool = true,
                packages: Cardinal? = nil,
                kinds: [Census.Kind]? = nil
            ) {
                self.law = law
                self.reading = reading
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
        /// is ingested and asked in one write that is rolled back, so the database keeps no row of it and every case
        /// runs on the same database.
        public static func violations<Database: ISO.`9075`.Database>(
            of case: Case,
            on database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            let (reading, rules) = (`case`.reading, `case`.rules)
            let (findings, packages, kinds) = try await database.withRollback { connection throws(ISO.`9075`.Error) in
                let ingestion = try Census.Store<Database>.ingest(reading, on: connection)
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
        /// Every law of the rules, each over an invented fleet of its own. A law that does not ask who states a layer is
        /// asked in each form a fleet has: as it is hosted and named today, in one organization, and in both at once.
        public static var all: [Self] {
            Census.Laws.Form.allCases.flatMap { form in laws(in: form).map { $0.restated(in: form) } }
                + placement + classes + statements + [order] + traits
        }

        /// The laws that hold however a fleet is hosted and named, over the fleets of `form`.
        static func laws(in form: Census.Laws.Form) -> [Self] {
            fleets(in: form) + nesting(in: form) + shapes(in: form) + edges(in: form) + duplicates(in: form) + glue(in: form)
                + kinds(in: form) + manifests(in: form) + heights(in: form) + spelling(in: form)
        }

        /// The case as it is said of `form`: today's form is said as written. In another form the law names the form,
        /// and what is expected comes in the order the packages' other names give: each rule's findings in the rule's
        /// own order, and the kinds by package and then by parent.
        func restated(in form: Census.Laws.Form) -> Self {
            let suffix: String
            switch form {
            case .organizations: return self
            case .one: suffix = "in one organization"
            case .both: suffix = "in a fleet that holds both forms"
            }
            func precedes(_ first: Census.Package.ID, _ second: Census.Package.ID) -> Bool {
                first.underlying.utf8.lexicographicallyPrecedes(second.underlying.utf8)
            }
            return .init(
                "\(law), \(suffix)",
                reading,
                asking: rules,
                finds: rules.flatMap { rule in Census.Rule.ordered(expected.filter { $0.rule == rule }) },
                ordered: ordered,
                packages: packages,
                kinds: kinds?.sorted { $0.package == $1.package ? precedes($0.parent, $1.parent) : precedes($0.package, $1.package) }
            )
        }

        /// Two atoms whose paths a language's collation orders one way and their bytes the other: a hyphen counts.
        static var order: Self {
            let form = Census.Laws.Form.organizations
            var reading = Census.Run.Reading.sound(in: form)
            reading.revisions += [
                .invented(organization: "swift-atoms", name: "swift-ab", products: ["AB"], targets: ["AB"], types: ["AB", "Gamma.Delta"]),
                .invented(organization: "swift-atoms", name: "swift-a-c", products: ["A C"], targets: ["A C"], types: ["AC", "Gamma.Delta"]),
            ]
            return .init(
                "findings come in the order of their bytes, whatever collation the database was made with",
                reading,
                finds: [
                    .init(rule: .duplicatePath, package: form.package(.atoms, "a-c"), detail: "Gamma.Delta"),
                    .init(rule: .duplicatePath, package: form.package(.atoms, "ab"), detail: "Gamma.Delta"),
                ]
            )
        }

        /// The two invented fleets, rule by rule.
        static func fleets(in form: Census.Laws.Form) -> [Self] {
            Census.Rule.allCases.map { rule in
                .init("a rule finds nothing in the sound fleet: \(rule.rawValue)", .sound(in: form), asking: [rule], finds: [])
            }
                + Census.Rule.allCases.map { rule in
                    .init(
                        "a rule finds what breaks it in the unsound fleet: \(rule.rawValue)",
                        .unsound(in: form),
                        asking: [rule],
                        finds: Census.Run.Reading.Unsound.findings(in: form).filter { $0.rule == rule }
                    )
                }
        }

        /// Where a layer comes from when a repository states none: the organization's own repository at the revision
        /// the run read.
        static var placement: [Self] {
            let form = Census.Laws.Form.organizations
            var outside = Census.Run.Reading.unsound(in: form)
            outside.revisions.removeAll { $0.revision.repository.organization != "swift-atoms" }

            var twice = Census.Run.Reading.unsound(in: form)
            twice.revisions.removeAll { $0.revision.repository.organization == "swift-molecules" }
            twice.revisions[1].declarations.append(
                .init(
                    package: form.package(.compositions, "gamma"),
                    target: "Gamma",
                    path: "Alpha.Beta",
                    condition: "os(Linux)",
                    file: "Sources/Gamma/Alpha.Beta+Linux.swift"
                )
            )

            var unplaced = Census.Run.Reading.unsound(in: form)
            unplaced.revisions.removeAll { $0.metadata.layer == .atoms }

            var control = Census.Run.Reading.unsound(in: form)
            control.revisions += [
                .governing("swift-institute", layer: .control),
                .invented(
                    organization: "swift-institute",
                    name: "delta",
                    dependencies: [form.slug(.compositions, "gamma")],
                    products: ["Other"],
                    targets: ["Delta Core"],
                    types: ["Alpha.Beta"]
                ),
            ]

            var product = Census.Run.Reading.unsound(in: form)
            product.revisions[1].metadata.class = .product

            return [
                .init(
                    "a dependency on a repository outside the run is no finding",
                    outside,
                    asking: [.layerDirection, .packageCycle],
                    finds: []
                ),
                .init("a path declared twice in one package is no duplicate", twice, asking: [.duplicatePath], finds: []),
                .init(
                    "a run that did not read an organization's own repository places none of its packages",
                    unplaced,
                    finds: Census.Run.Reading.Unsound.findings(in: form).filter {
                        $0.package != form.package(.atoms, "alpha") && $0.rule != .kindPackage && $0.rule != .packageCycle
                            && $0.rule != .layerPlacement
                    },
                    kinds: []
                ),
                .init("the control organization is in no layer", control, finds: Census.Run.Reading.Unsound.findings(in: form)),
                .init(
                    "a dependency on a repository that is no library is no finding",
                    product,
                    asking: [.layerDirection, .packageCycle],
                    finds: []
                ),
            ]
        }

        /// Where a layer comes from when a repository states one: the repository, before its organization.
        static var statements: [Self] {
            let one = Census.Laws.Form.one
            var alone = Census.Run.Reading.unsound(in: one)
            alone.revisions.removeAll { $0.packages.isEmpty }

            var governed = Census.Run.Reading.unsound(in: one)
            governed.revisions.removeAll { $0.packages.isEmpty }
            governed.revisions.append(.governing("rule-codes", layer: .control, commit: .invented(2)))

            var restated = Census.Run.Reading.unsound
            for index in restated.revisions.indices where !restated.revisions[index].packages.isEmpty {
                restated.revisions[index].metadata.layer = .atoms
            }

            return [
                .init(
                    "a repository states its own layer: a run that read no organization's repository places it",
                    alone,
                    finds: Census.Run.Reading.Unsound.findings(in: one),
                    kinds: Census.Run.Reading.Unsound.kinds(in: one)
                ),
                .init(
                    "a repository's own layer goes before its organization's: the control organization's libraries that state a layer are judged",
                    governed,
                    finds: Census.Run.Reading.Unsound.findings(in: one),
                    kinds: Census.Run.Reading.Unsound.kinds(in: one)
                ),
                .init(
                    "a repository's own layer goes before its organization's: every library that states atoms is an atom",
                    restated,
                    asking: [.layerDirection, .layerPlacement],
                    finds: []
                ),
                .init(
                    "a repository that states no layer, in an organization that states none, is not judged",
                    fleet(in: one, with: "rule-codes", name: "omega", class: nil),
                    finds: []
                ),
                .init(
                    "a repository that states no layer has its organization's, in the one organization too",
                    fleet(in: one, with: "rule-codes", name: "omega", class: nil).governed(by: "rule-codes", layer: .atoms),
                    finds: judged(in: one, "rule-codes/omega"),
                    ordered: false
                ),
                .init(
                    "a repository's own layer goes before its organization's: an atom's organization does not make a composition an atom",
                    fleet(with: "swift-atoms", layer: .compositions, class: nil),
                    finds: [.init(rule: .duplicatePath, package: "swift-atoms/swift-omega", detail: "Alpha.Beta")]
                ),
                .init(
                    "a repository that states the control layer is not judged, in a layer's organization too",
                    fleet(with: "swift-atoms", layer: .control, class: nil),
                    finds: []
                ),
                .init(
                    "a pre-Institute library that states its own layer is judged by it, whatever its destination states",
                    fleet(with: "invented", layer: .atoms, class: .preInstitute(destination: "invented")),
                    finds: judged("invented/swift-omega"),
                    ordered: false
                ),
                .init(
                    "a repository of another class is stored and not judged, though it states a layer",
                    fleet(in: one, with: "rule-codes", name: "omega", layer: .atoms, class: .product),
                    finds: [],
                    packages: 9
                ),
            ]
        }

        /// Who is judged: a library of one of the four layers, by its class.
        static var classes: [Self] {
            let form = Census.Laws.Form.organizations
            let naming: [Census.Rule] = [.duplicatePath]
            let others: [Census.Repository.Class] = [
                .product, .instance, .host, .house, .film, .statute, .statuteComposition, Census.Repository.Class.none,
            ]
            return [
                .init(
                    "a library of a layer is judged when it states nothing",
                    fleet(with: "swift-atoms", class: nil),
                    finds: judged(form.package(.atoms, "omega")),
                    ordered: false
                ),
                .init(
                    "a library of a layer is judged when it says so",
                    fleet(with: "swift-atoms", class: .library),
                    finds: judged(form.package(.atoms, "omega")),
                    ordered: false
                ),
                .init(
                    "a pre-Institute library is judged by the layer of its destination: atoms",
                    fleet(with: "invented", class: .preInstitute(destination: "swift-atoms")),
                    finds: judged("invented/swift-omega"),
                    ordered: false
                ),
                .init(
                    "a pre-Institute library is judged by the layer of its destination: no dependency of a composition points up",
                    fleet(with: "invented", class: .preInstitute(destination: "swift-compositions")),
                    asking: [.layerDirection],
                    finds: []
                ),
                .init(
                    "a pre-Institute library is judged by the layer of its destination: a composition's names",
                    fleet(with: "invented", class: .preInstitute(destination: "swift-compositions")),
                    asking: naming,
                    finds: judged("invented/swift-omega").filter { naming.contains($0.rule) },
                    ordered: false
                ),
                .init(
                    "a pre-Institute library going to an organization without a layer is not judged",
                    fleet(with: "invented", class: .preInstitute(destination: "invented")),
                    finds: []
                ),
                .init("a library outside every layer is not judged", fleet(with: "invented", class: .library), finds: []),
                .init(
                    "a repository whose metadata could not be read is not judged: nothing is assumed of it",
                    fleet(with: "swift-atoms", class: nil, unread: "invented"),
                    finds: []
                ),
            ]
                + others.map { stated in
                    .init(
                        "a repository of another class is stored and not judged, in a layer's organization too: \(Census.Repository.Word(stated))",
                        fleet(with: "swift-atoms", class: stated),
                        finds: [],
                        packages: 9
                    )
                }
        }

        /// A nested package is judged for what it takes, and a test fixture never.
        static func nesting(in form: Census.Laws.Form) -> [Self] {
            let nested: Census.Package.ID = .init("\(form.package(.atoms, "alpha"))/Benchmarks")
            let fixtures: [Census.Package.ID] = [
                .init("\(form.package(.atoms, "alpha"))/Tests/Fixtures/Nested"), .init("\(form.package(.atoms, "alpha"))/Tests"), .init("\(form.package(.atoms, "alpha"))/Examples/Tests/Nested"),
            ]
            return [
                .init(
                    "a nested package is judged by the layer rule, by no naming rule, and makes no package cycle",
                    fleet(in: form, nesting: nested),
                    finds: [.init(rule: .layerDirection, package: nested, detail: form.identity(.compositions, "gamma"))]
                )
            ]
                + fixtures.map { path in
                    .init("a test fixture is never judged: \(path.underlying)", fleet(in: form, nesting: path), finds: [])
                }
        }

        /// What the decided shapes come to.
        static func shapes(in form: Census.Laws.Form) -> [Self] {
            var specification = Census.Run.Reading.sound(in: form)
            specification.revisions += form.isMoved(.standards) ? [] : form.governing([.standards], at: .invented(1))
            specification.revisions += [
                form.library(
                    .standards,
                    "sigma",
                    products: ["Sigma", "Sigma Grid", "Sigma Dublin Core"],
                    targets: ["Sigma", "Sigma Grid", "Sigma Dublin Core"],
                    types: ["Sigma"]
                ),
                form.library(
                    .standards,
                    "sigma-tau",
                    dependencies: [form.slug(.standards, "sigma")],
                    products: ["Sigma Tau"],
                    targets: ["Sigma Tau"],
                    types: ["Sigma.Tau"]
                ),
            ]
            var hoisted = Census.Run.Reading.sound(in: form)
            var nu = form.library(
                .molecules,
                "alpha-nu",
                dependencies: [form.slug(.atoms, "alpha")],
                products: ["Alpha Nu"],
                targets: ["Alpha Nu"],
                types: ["__AlphaNu"]
            )
            nu.declarations.append(
                .init(
                    package: form.package(.molecules, "alpha-nu"),
                    target: "Alpha Nu",
                    path: "Alpha.Nu",
                    kind: .typealias,
                    aliased: "__AlphaNu",
                    file: "Sources/Alpha Nu/Alpha.Nu.swift"
                )
            )
            hoisted.revisions.append(nu)
            let folding = Census.Kind(package: form.package(.molecules, "alpha-nu"), parent: form.package(.atoms, "alpha"), standing: .fold, round: 1)
            return [
                .init(
                    "a type declared beside its namespace and named into it by a typealias is a kind at the path the typealias names",
                    hoisted,
                    finds: [.init(rule: .kindPackage, package: folding.package, detail: folding.parent.underlying)],
                    kinds: Census.Run.Reading.Sound.kinds(in: form) + [folding]
                ),
                .init(
                    "a kind is a package of its own when its parent cannot take its dependencies: one reaches the parent, or is in a layer above it",
                    .sound(in: form),
                    asking: [.kindPackage],
                    finds: [],
                    kinds: Census.Run.Reading.Sound.kinds(in: form)
                ),
                .init(
                    "a kind that could be a part of its parent is found, and one that could not is only listed",
                    .unsound(in: form),
                    asking: [.kindPackage],
                    finds: Census.Run.Reading.Unsound.findings(in: form).filter { $0.rule == .kindPackage },
                    kinds: Census.Run.Reading.Unsound.kinds(in: form)
                ),
                .init(
                    "a specification is no kind of another",
                    specification,
                    finds: [],
                    kinds: Census.Run.Reading.Sound.kinds(in: form)
                ),
            ]
        }

        /// What an edge is: a regular target that takes a product, in the merged layers, with a trait or without.
        static func edges(in form: Census.Laws.Form) -> [Self] {
            let up = invented(form, .atoms, "nu", takes: [form.slug(.standards, "omicron")])
            let level = invented(form, .atoms, "pi", takes: [form.slug(.molecules, "xi")])
            var tested = invented(form, .atoms, "rho", targets: ["Rho", "Rho Test Support"])
            tested.dependencies.append(
                .init(package: form.package(.atoms, "rho"), identity: .init(form.identity(.compositions, "sigma")), location: "https://github.com/\(form.slug(.compositions, "sigma")).git")
            )
            tested.requirements += [
                .init(package: form.package(.atoms, "rho"), target: "Rho Tests", name: "Sigma", provider: .init(form.identity(.compositions, "sigma"))),
                .init(package: form.package(.atoms, "rho"), target: "Rho Test Support", name: "Sigma", provider: .init(form.identity(.compositions, "sigma"))),
            ]
            var gated = invented(form, .atoms, "tau", takes: [form.slug(.compositions, "upsilon")])
            gated.gate(.init(form.identity(.compositions, "upsilon")))
            let cycle = fleet(
                in: form,
                [
                    up, level, tested, gated,
                    invented(form, .standards, "omicron"),
                    invented(form, .molecules, "xi"),
                    invented(form, .compositions, "sigma", takes: [form.slug(.atoms, "rho")]),
                    invented(form, .compositions, "upsilon", takes: [form.slug(.atoms, "tau")]),
                    invented(form, .atoms, "phi", takes: [form.slug(.atoms, "chi")]),
                    invented(form, .atoms, "chi", takes: [form.slug(.atoms, "phi")]),
                ]
            )
            return [
                .init(
                    "atoms and molecules are one layer: an atom that takes a molecule is no finding, one that takes a standard is",
                    cycle,
                    asking: [.layerDirection],
                    finds: [
                        .init(rule: .layerDirection, package: form.package(.atoms, "nu"), detail: form.identity(.standards, "omicron")),
                        .init(rule: .layerDirection, package: form.package(.atoms, "tau"), detail: form.identity(.compositions, "upsilon")),
                    ]
                ),
                .init(
                    "an edge only a test target or a Test Support target takes is no edge, and a gated edge makes no cycle",
                    cycle,
                    asking: [.packageCycle],
                    finds: [
                        .init(rule: .packageCycle, package: form.package(.atoms, "chi"), detail: form.package(.atoms, "phi").underlying),
                        .init(rule: .packageCycle, package: form.package(.atoms, "phi"), detail: form.package(.atoms, "chi").underlying),
                    ]
                ),
            ]
        }

        /// Who a duplicated path falls on, and what a path is.
        static func duplicates(in form: Census.Laws.Form) -> [Self] {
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
            let nu = invented(form, .atoms, "nu", types: ["Nu", "Nu.Value"])
            let xi = invented(form, .atoms, "xi")
            var hidden = invented(form, .atoms, "xi", targets: ["Xi", "Xi Internal"])
            hidden = declared(hidden, "Nu.Value", target: "Xi Internal")
            var reached = hidden
            reached.requirements.append(.init(package: form.package(.atoms, "xi"), target: "Xi", kind: .target, name: "Xi Internal"))
            return [
                .init(
                    "a duplicated path falls on the package that does not claim it, and not on the one that does",
                    fleet(in: form, [nu, declared(xi, "Nu.Value")]),
                    asking: [.duplicatePath],
                    finds: [.init(rule: .duplicatePath, package: form.package(.atoms, "xi"), detail: "Nu.Value")]
                ),
                .init(
                    "a top-level type declared by two packages is left to institute lint",
                    fleet(in: form, [nu, declared(declared(xi, "Nu"), "Rho"), declared(invented(form, .atoms, "chi"), "Rho")]),
                    asking: [.duplicatePath],
                    finds: []
                ),
                .init(
                    "a duplicated path that no package claims falls on every package that declares it",
                    fleet(in: form, [declared(nu, "Rho.Value"), declared(xi, "Rho.Value")]),
                    asking: [.duplicatePath],
                    finds: [
                        .init(rule: .duplicatePath, package: form.package(.atoms, "nu"), detail: "Rho.Value"),
                        .init(rule: .duplicatePath, package: form.package(.atoms, "xi"), detail: "Rho.Value"),
                    ]
                ),
                .init(
                    "a standard does not claim the path of its concept without `standard`: the path falls on it alone",
                    fleet(in: form, [nu, invented(form, .standards, "nu-standard", types: ["Nu", "Nu.Value"])]),
                    asking: [.duplicatePath],
                    finds: [.init(rule: .duplicatePath, package: form.package(.standards, "nu-standard"), detail: "Nu.Value")]
                ),
                .init(
                    "a claim is read from the path's first component: a document under an authority's namespace is claimed by the name that holds the authority",
                    fleet(
                        in: form,
                        [
                            declared(invented(form, .standards, "abc-1234", types: ["ABC"]), "Authority.ABC.1234.Value"),
                            declared(invented(form, .standards, "authority-abc-1234", types: ["Authority"]), "Authority.ABC.1234.Value"),
                        ]
                    ),
                    asking: [.duplicatePath],
                    finds: [.init(rule: .duplicatePath, package: form.package(.standards, "abc-1234"), detail: "Authority.ABC.1234.Value")]
                ),
                .init(
                    "two types of one path under different requirements are two types, and under the same requirements one",
                    fleet(
                        in: form,
                        [
                            declared(nu, "Nu.Rho", requirements: "Tag == Nu"),
                            declared(declared(xi, "Nu.Rho", requirements: "Tag == Xi"), "Nu.Sigma", requirements: "Tag == Nu"),
                            declared(invented(form, .atoms, "chi"), "Nu.Sigma", requirements: "Tag == Nu"),
                        ]
                    ),
                    asking: [.duplicatePath],
                    finds: [
                        .init(rule: .duplicatePath, package: form.package(.atoms, "chi"), detail: "Nu.Sigma where Tag == Nu"),
                        .init(rule: .duplicatePath, package: form.package(.atoms, "xi"), detail: "Nu.Sigma where Tag == Nu"),
                    ]
                ),
                .init(
                    "a typealias duplicates a type, and a macro is no type",
                    fleet(
                        in: form,
                        [
                            declared(nu, "Rho.Value", kind: .macro),
                            declared(declared(xi, "Nu.Value", kind: .typealias), "Rho.Value", kind: .macro),
                        ]
                    ),
                    asking: [.duplicatePath],
                    finds: [.init(rule: .duplicatePath, package: form.package(.atoms, "xi"), detail: "Nu.Value")]
                ),
                .init(
                    "a declaration in a target no library product ships is not judged",
                    fleet(in: form, [nu, hidden]),
                    asking: [.duplicatePath],
                    finds: []
                ),
                .init(
                    "a declaration in a target that a shipped target depends on is judged",
                    fleet(in: form, [nu, reached]),
                    asking: [.duplicatePath],
                    finds: [.init(rule: .duplicatePath, package: form.package(.atoms, "xi"), detail: "Nu.Value")]
                ),
            ]
        }

        /// What a glue package is: public members, and no public type, typealias or macro but enums without cases.
        static func glue(in form: Census.Laws.Form) -> [Self] {
            func joining(_ name: String, _ declarations: [(Census.Declaration.Path, Census.Declaration.Kind)], isStatic: Bool) -> Census.Revision.Facts {
                var facts = invented(form, .compositions, name, takes: [form.slug(.atoms, "nu"), form.slug(.atoms, "xi")], types: [])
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
                        in: form,
                        [
                            invented(form, .atoms, "nu"),
                            invented(form, .atoms, "xi"),
                            joining("nu-xi", [], isStatic: false),
                            joining("xi-nu", [("XiNu", .enum)], isStatic: true),
                            joining("nu-rho", [("NuRho", .struct)], isStatic: false),
                            joining("nu-sigma", [("NuSigma", .macro)], isStatic: false),
                            invented(form, .compositions, "tau", types: []),
                        ]
                    ),
                    asking: [.gluePackage],
                    finds: [
                        .init(rule: .gluePackage, package: form.package(.compositions, "nu-xi"), detail: "nuxi"),
                        .init(rule: .gluePackage, package: form.package(.compositions, "xi-nu"), detail: "xinu"),
                    ]
                ),
                .init(
                    """
                    a library of class extensions is glue by design and stays at the layer it states: neither glue package \
                    nor layer placement asks it, the same package of no class is asked by both, and a package that takes it \
                    is judged as before
                    """,
                    fleet(
                        in: form,
                        [
                            invented(form, .atoms, "nu"),
                            invented(form, .atoms, "xi"),
                            joining("nu-xi", [], isStatic: false),
                            extended(joining("xi-nu", [], isStatic: false)),
                            invented(form, .atoms, "zeta", takes: [form.slug(.compositions, "xi-nu")]),
                        ]
                    ),
                    asking: [.gluePackage, .layerPlacement, .layerDirection],
                    finds: [
                        .init(rule: .layerDirection, package: form.package(.atoms, "zeta"), detail: form.identity(.compositions, "xi-nu")),
                        .init(rule: .gluePackage, package: form.package(.compositions, "nu-xi"), detail: "nuxi"),
                        .init(rule: .layerPlacement, package: form.package(.compositions, "nu-xi"), detail: "atoms"),
                    ],
                    ordered: false
                ),
            ]
        }

        /// `facts` as a library that states the class `extensions`.
        static func extended(_ facts: Census.Revision.Facts) -> Census.Revision.Facts {
            var facts = facts
            facts.metadata.class = .extensions
            return facts
        }

        /// How kinds fold, round by round, and why one cannot.
        static func kinds(in form: Census.Laws.Form) -> [Self] {
            let phi = invented(form, .atoms, "phi")
            func kind(_ name: String, _ path: Census.Declaration.Path, takes: [GitHub.Repository.Slug] = []) -> Census.Revision.Facts {
                invented(form, .molecules, name, takes: [form.slug(.atoms, "phi")] + takes, types: [path])
            }
            var sheltered = kind("phi-chi", "Phi.Chi")
            sheltered.gate(.init(form.identity(.atoms, "phi")))
            var gated = kind("phi-omega", "Phi.Omega", takes: [form.slug(.molecules, "upsilon")])
            gated.gate(.init(form.identity(.molecules, "upsilon")))
            return [
                .init(
                    "a kind folds in round 1, and one that takes a sibling kind folds in the round after it",
                    fleet(in: form, [phi, kind("phi-sigma", "Phi.Sigma", takes: [form.slug(.molecules, "phi-tau")]), kind("phi-tau", "Phi.Tau")]),
                    asking: [.kindPackage],
                    finds: [
                        .init(rule: .kindPackage, package: form.package(.molecules, "phi-sigma"), detail: form.package(.atoms, "phi").underlying),
                        .init(rule: .kindPackage, package: form.package(.molecules, "phi-tau"), detail: form.package(.atoms, "phi").underlying),
                    ],
                    kinds: [
                        .init(package: form.package(.molecules, "phi-sigma"), parent: form.package(.atoms, "phi"), standing: .fold, round: 2),
                        .init(package: form.package(.molecules, "phi-tau"), parent: form.package(.atoms, "phi"), standing: .fold, round: 1),
                    ]
                ),
                .init(
                    "of two kinds that would each fold alone, the one that folds first leaves the other on a cycle",
                    fleet(
                        in: form,
                        [
                            phi, sheltered, kind("phi-psi", "Phi.Psi", takes: [form.slug(.molecules, "upsilon")]),
                            invented(form, .molecules, "upsilon", takes: [form.slug(.molecules, "phi-chi")]),
                        ]
                    ),
                    asking: [.kindPackage],
                    finds: [.init(rule: .kindPackage, package: form.package(.molecules, "phi-chi"), detail: form.package(.atoms, "phi").underlying)],
                    kinds: [
                        .init(package: form.package(.molecules, "phi-chi"), parent: form.package(.atoms, "phi"), standing: .fold, round: 1),
                        .init(package: form.package(.molecules, "phi-psi"), parent: form.package(.atoms, "phi"), standing: .cycle),
                    ]
                ),
                .init(
                    "a kind that takes a library above its parent's layer stands on layer, and a gated edge does not keep a kind from folding",
                    fleet(
                        in: form,
                        [
                            phi, gated, kind("phi-rho", "Phi.Rho", takes: [form.slug(.standards, "omicron")]),
                            invented(form, .standards, "omicron"),
                            invented(form, .molecules, "upsilon", takes: [form.slug(.atoms, "phi")]),
                        ]
                    ),
                    asking: [.kindPackage],
                    finds: [.init(rule: .kindPackage, package: form.package(.molecules, "phi-omega"), detail: form.package(.atoms, "phi").underlying)],
                    kinds: [
                        .init(package: form.package(.molecules, "phi-omega"), parent: form.package(.atoms, "phi"), standing: .fold, round: 1),
                        .init(package: form.package(.molecules, "phi-rho"), parent: form.package(.atoms, "phi"), standing: .layer),
                    ]
                ),
            ]
        }

        /// A manifest of a library that does not evaluate, and one that is a test fixture.
        static func manifests(in form: Census.Laws.Form) -> [Self] {
            var nu = invented(form, .atoms, "nu")
            nu.failures += [
                .init(package: .init("\(form.package(.atoms, "nu"))/Examples"), reason: "invented: no manifest"),
                .init(package: .init("\(form.package(.atoms, "nu"))/Tests/Fixture"), reason: "invented: a fixture"),
            ]
            return [
                .init(
                    "a manifest of a library that does not evaluate is found, and one under Tests is not",
                    fleet(in: form, [nu]),
                    asking: [.unreadManifest],
                    finds: [.init(rule: .unreadManifest, package: .init("\(form.package(.atoms, "nu"))/Examples"), detail: "invented: no manifest")]
                )
            ]
        }

        /// What keeps a composition a composition, and what does not.
        static func heights(in form: Census.Laws.Form) -> [Self] {
            func composition(_ name: String, takes: [GitHub.Repository.Slug] = [], targets: [Package::Package.Target.Name]? = nil) -> Census.Revision.Facts {
                invented(form, .compositions, name, takes: [form.slug(.atoms, "nu")] + takes, targets: targets)
            }
            func importing(_ module: String, in target: Package::Package.Target.Name, _ facts: Census.Revision.Facts) -> Census.Revision.Facts {
                var facts = facts
                facts.imports.append(.init(package: facts.packages[0].id, target: target, module: module))
                return facts
            }
            var gated = composition("pi", takes: [form.slug(.standards, "xi")])
            gated.gate(.init(form.identity(.standards, "xi")))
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
            named.requirements.append(.init(package: named.packages[0].id, target: "Kappa", name: "Kernel", provider: .init(form.identity(.atoms, "nu"))))
            var unshipped = composition("lambda")
            unshipped.products = []
            return [
                .init(
                    """
                    what only a Test Support target takes, a framework a test target imports, and an import of a module \
                    the target takes under a framework's name keep no composition up; one that ships no target is not \
                    asked
                    """,
                    fleet(
                        in: form,
                        [
                            invented(form, .atoms, "nu"),
                            support,
                            importing("AppKit", in: "Iota Tests", composition("iota")),
                            importing("Kernel", in: "Kappa", named),
                            unshipped,
                        ]
                    ),
                    asking: [.layerPlacement],
                    finds: [
                        .init(rule: .layerPlacement, package: form.package(.compositions, "iota"), detail: "atoms"),
                        .init(rule: .layerPlacement, package: form.package(.compositions, "kappa"), detail: "atoms"),
                        .init(rule: .layerPlacement, package: form.package(.compositions, "omega"), detail: "atoms"),
                    ]
                ),
                .init(
                    """
                    a composition that takes atoms alone is placed too high, also when only a macro target takes an outside \
                    package or only a target beside its primary target imports a platform framework; one that takes a \
                    standard, gated or not, or an outside package, or whose own model imports a platform framework, is not
                    """,
                    fleet(
                        in: form,
                        [
                            invented(form, .atoms, "nu"),
                            invented(form, .standards, "xi"),
                            composition("omicron"),
                            gated,
                            macro,
                            composition("sigma", takes: [.init(owner: "invented", name: "outside")]),
                            importing("Metal", in: "Tau Metal", beside),
                            importing("AppKit", in: "Upsilon", composition("upsilon")),
                            importing("Metal", in: "Phi Metal", parts),
                            importing("Foundation", in: "Chi", composition("chi")),
                            composition("psi", takes: [form.slug(.standards, "xi")]),
                        ]
                    ),
                    asking: [.layerPlacement],
                    finds: [
                        .init(rule: .layerPlacement, package: form.package(.compositions, "chi"), detail: "atoms"),
                        .init(rule: .layerPlacement, package: form.package(.compositions, "omicron"), detail: "atoms"),
                        .init(rule: .layerPlacement, package: form.package(.compositions, "rho"), detail: "atoms"),
                        .init(rule: .layerPlacement, package: form.package(.compositions, "tau"), detail: "atoms"),
                    ]
                ),
            ]
        }

        /// What engines would read apart: the case of a name. A target's name is compared byte for byte, and a
        /// dependency's URL names its repository in any case.
        static func spelling(in form: Census.Laws.Form) -> [Self] {
            var nu = invented(form, .atoms, "nu", targets: ["Nu", "Nu test support", "Nu core"])
            nu.products.append(.init(package: form.package(.atoms, "nu"), name: "Nu test support", targets: ["Nu test support"]))
            nu.declarations.append(
                .init(package: form.package(.atoms, "nu"), target: "Nu test support", path: "Xi.Value", file: "Sources/Nu test support/Xi.swift")
            )
            var pi = invented(form, .atoms, "pi")
            pi.dependencies.append(
                .init(
                    package: form.package(.atoms, "pi"),
                    identity: .init(form.identity(.standards, "omicron")),
                    location: "https://github.com/\(form.slug(.standards, "omicron").description.uppercased()).git"
                )
            )
            pi.requirements.append(.init(package: form.package(.atoms, "pi"), target: "Pi", name: "Omicron", provider: .init(form.identity(.standards, "omicron"))))
            return [
                .init(
                    "a target named in another case is no Test Support target",
                    fleet(in: form, [nu, invented(form, .atoms, "xi", types: ["Xi", "Xi.Value"])]),
                    asking: [.duplicatePath],
                    finds: [.init(rule: .duplicatePath, package: form.package(.atoms, "nu"), detail: "Xi.Value")]
                ),
                .init(
                    "a dependency's URL names its repository whatever the case it is written in",
                    fleet(in: form, [pi, invented(form, .standards, "omicron")]),
                    asking: [.layerDirection],
                    finds: [.init(rule: .layerDirection, package: form.package(.atoms, "pi"), detail: form.identity(.standards, "omicron"))]
                ),
            ]
        }

        /// An invented library `words` of `layer`, hosted and named as `form` does, with one product and one target
        /// named for it, that takes each of `takes` from its first target and declares each of `types` there; by default
        /// the type its name claims.
        static func invented(
            _ form: Census.Laws.Form,
            _ layer: Census.Layer,
            _ words: String,
            takes: [GitHub.Repository.Slug] = [],
            targets: [Package::Package.Target.Name]? = nil,
            types: [Census.Declaration.Path]? = nil
        ) -> Census.Revision.Facts {
            let capitalized = words.split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }
            let primary = Package::Package.Target.Name(capitalized.joined(separator: " "))
            return form.library(
                layer,
                words,
                dependencies: takes,
                products: [.init(primary.underlying)],
                targets: targets ?? [primary],
                types: types ?? [.init([capitalized.joined()])]
            )
        }

        /// `revisions` with the `.github` repositories `form` has for the four layers.
        static func fleet(in form: Census.Laws.Form, _ revisions: [Census.Revision.Facts]) -> Census.Run.Reading {
            .init(
                name: "invented",
                at: .init(secondsSinceUnixEpoch: 1_795_000_000),
                revisions: revisions + form.governing([.atoms, .molecules, .compositions, .standards], at: .invented(1))
            )
        }

        /// The sound fleet in `form` and one more repository, `<organization>/<name>`, that does what a rule forbids a
        /// library of the atoms layer: it takes a composition and declares a path the molecule claims.
        static func fleet(
            in form: Census.Laws.Form = .organizations,
            with organization: GitHub.Owner.Login,
            name: GitHub.Repository.Name = "swift-omega",
            layer: Census.Layer? = nil,
            class: Census.Repository.Class?,
            unread: String? = nil
        ) -> Census.Run.Reading {
            var reading = Census.Run.Reading.sound(in: form)
            var offender = Census.Revision.Facts.invented(
                organization: organization,
                name: name,
                layer: layer,
                class: `class`,
                dependencies: [form.slug(.compositions, "gamma")],
                products: ["Omega Core"],
                targets: ["Omega Core"],
                types: ["Alpha.Beta"]
            )
            offender.metadata.unread = unread
            reading.revisions.append(offender)
            return reading
        }

        /// What the rules find when the offender of ``fleet(in:with:name:layer:class:unread:)`` is judged as an atom.
        static func judged(in form: Census.Laws.Form = .organizations, _ package: Census.Package.ID) -> [Census.Finding] {
            [
                .init(rule: .layerDirection, package: package, detail: form.identity(.compositions, "gamma")),
                .init(rule: .duplicatePath, package: package, detail: "Alpha.Beta"),
            ]
        }

        /// The sound fleet in `form` with one more package in its atom, at `path`: it does everything a rule forbids.
        static func fleet(in form: Census.Laws.Form, nesting path: Census.Package.ID) -> Census.Run.Reading {
            var reading = Census.Run.Reading.sound(in: form)
            reading.revisions[0].hold(
                .init(id: path, name: "Nested", isNested: true, tools: .init(major: 6, minor: 4, patch: 0)),
                dependencies: [form.slug(.compositions, "gamma")],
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
