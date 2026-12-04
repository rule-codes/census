#if Store && Rules
    public import Census
    public import Git
    public import GitHub
    import Package
    import Package_Manager_Model
    import Path
    public import Tagged
    import Text
    import Time
    import Version

    extension Census.Run.Reading {
        /// An invented fleet that breaks no rule: three organizations that each state their layer, two atoms, a molecule
        /// over them, a composition over the first atom and the molecule with a nested benchmark package, two more
        /// compositions, and a product outside the layers. Each composition needs its layer: `swift-gamma` imports a platform
        /// framework where its own model is declared, `swift-mu` takes a package outside the fleet, and `swift-eta-theta`
        /// takes `swift-mu`. Its kinds are packages for a reason: `swift-alpha-beta`
        /// depends on an atom that depends on its parent, and `swift-eta-theta` on a composition, a layer above its
        /// parent's. `Alpha.Kappa` is a kind held in its parent's package. The product and the nested package do what a
        /// rule forbids a layer's root package: the rules do not ask them. It also holds what each rule must leave alone:
        /// an internal type and a test target's type at a path another package declares, a `Test Support` target, and a
        /// manifest that does not evaluate outside the layers. This is the fleet in today's form, ``Census/Laws/Form/organizations``.
        public static var sound: Self { sound(in: .organizations) }

        /// ``sound`` as `form` hosts and names it: the same fleet, which breaks no rule in either form.
        public static func sound(in form: Census.Laws.Form) -> Self {
            var alpha = form.library(
                .atoms,
                "alpha",
                products: ["Alpha", "Alpha Test Support"],
                targets: ["Alpha", "Alpha Test Support"],
                types: ["Alpha", "Alpha.Kappa"]
            )
            alpha.declarations.append(
                .init(
                    package: form.package(.atoms, "alpha"),
                    target: "Alpha Test Support",
                    path: "Gamma",
                    file: "Sources/Alpha Test Support/Gamma.swift"
                )
            )
            var beta = form.library(
                .molecules,
                "alpha-beta",
                dependencies: [form.slug(.atoms, "alpha"), form.slug(.atoms, "eta")],
                products: ["Alpha Beta"],
                targets: ["Alpha Beta"],
                types: ["Alpha.Beta"]
            )
            beta.declarations += [
                .init(
                    package: form.package(.molecules, "alpha-beta"),
                    target: "Alpha Beta",
                    path: "Gamma",
                    access: .internal,
                    file: "Sources/Alpha Beta/Gamma.swift"
                ),
                .init(
                    package: form.package(.molecules, "alpha-beta"),
                    target: "Alpha Beta Tests",
                    path: "Gamma",
                    file: "Tests/Alpha Beta Tests/Gamma.swift"
                ),
            ]
            var gamma = form.library(
                .compositions,
                "gamma",
                dependencies: [form.slug(.atoms, "alpha"), form.slug(.molecules, "alpha-beta")],
                products: ["Gamma", "Gamma Words"],
                targets: ["Gamma", "Gamma Words"],
                types: ["Gamma"]
            )
            gamma.imports.append(.init(package: form.package(.compositions, "gamma"), target: "Gamma", module: "AppKit"))
            var delta = Census.Revision.Facts.invented(
                organization: "invented",
                name: "delta",
                dependencies: [form.slug(.compositions, "gamma")],
                products: ["Other"],
                targets: ["Delta", "Delta Core"],
                types: ["Delta", "Gamma"]
            )
            delta.products.append(
                .init(package: "invented/delta", name: "delta-tool", kind: .executable, targets: ["Delta"])
            )
            delta.failures.append(.init(package: "invented/delta/Broken", reason: "invented: the manifest does not evaluate"))
            let benchmarks: Census.Package.ID = .init("\(form.package(.compositions, "gamma"))/Benchmarks")
            gamma.packages.append(.init(id: benchmarks, name: "Benchmarks", isNested: true, tools: .init(major: 6, minor: 4, patch: 0)))
            gamma.products.append(.init(package: benchmarks, name: "Benchmarks", targets: ["Benchmarks Shared"]))
            gamma.targets.append(.init(package: benchmarks, name: "Benchmarks Shared", path: "Benchmarks/Sources/Benchmarks Shared"))
            gamma.declarations.append(
                .init(
                    package: benchmarks,
                    target: "Benchmarks Shared",
                    path: "Alpha",
                    file: "Benchmarks/Sources/Benchmarks Shared/Alpha.swift"
                )
            )
            let eta = form.library(
                .atoms,
                "eta",
                dependencies: [form.slug(.atoms, "alpha")],
                products: ["Eta"],
                targets: ["Eta"],
                types: ["Eta"]
            )
            let mu = form.library(
                .compositions,
                "mu",
                dependencies: [.init(owner: "invented", name: "outside")],
                products: ["Mu"],
                targets: ["Mu"],
                types: ["Mu"]
            )
            let theta = form.library(
                .compositions,
                "eta-theta",
                dependencies: [form.slug(.atoms, "eta"), form.slug(.compositions, "mu")],
                products: ["Eta Theta"],
                targets: ["Eta Theta"],
                types: ["Eta.Theta"]
            )
            return .init(
                name: "sound",
                at: .init(secondsSinceUnixEpoch: 1_795_000_000),
                revisions: [alpha, beta, gamma, delta, eta, mu, theta] + form.governing(at: .invented(1))
            )
        }

        /// The sound fleet's first three repositories at later commits, and four more, breaking every rule at least once.
        /// ``Unsound/findings`` lists what the rules must find in it. `swift-alpha`, `swift-alpha-beta` and `swift-gamma`
        /// take each other round a cycle, and the molecule takes the composition, a layer up; `swift-gamma` declares a path
        /// the molecule claims, and holds a manifest that does not evaluate and one under `Tests` that is a fixture;
        /// `swift-alpha-delta` is a kind that folds; `swift-alpha-gamma` is glue; `swift-gamma` takes an atom alone, so it is
        /// placed too high. It also holds what the rules must leave
        /// alone: `swift-alpha`, `swift-alpha-beta`, `swift-zeta` and `swift-kappa` also break the one-package rules that
        /// are `institute lint`'s (strata, products, secondary dependencies), which census does not ask.
        public static var unsound: Self { unsound(in: .organizations) }

        /// ``unsound`` as `form` hosts and names it: the same fleet, which breaks the same rules in either form.
        public static func unsound(in form: Census.Laws.Form) -> Self {
            let commit = Git.Object.ID.invented(2)
            let alpha = form.library(
                .atoms,
                "alpha",
                commit: commit,
                dependencies: [form.slug(.molecules, "alpha-beta")],
                products: ["Alpha"],
                targets: ["Alpha", "Alpha Core"],
                types: ["Alpha"]
            )
            let beta = form.library(
                .molecules,
                "alpha-beta",
                commit: commit,
                dependencies: [form.slug(.atoms, "alpha"), form.slug(.compositions, "gamma")],
                products: ["Beta"],
                targets: ["Beta", "Beta Shared"],
                types: ["Alpha.Beta"]
            )
            var gamma = form.library(
                .compositions,
                "gamma",
                commit: commit,
                dependencies: [form.slug(.atoms, "alpha")],
                products: ["Gamma"],
                targets: ["Gamma"],
                types: ["Gamma", "Alpha.Beta"]
            )
            gamma.failures += [
                .init(package: .init("\(form.package(.compositions, "gamma"))/Broken"), reason: "invented: the manifest does not evaluate"),
                .init(package: .init("\(form.package(.compositions, "gamma"))/Tests/Fixture"), reason: "invented: a fixture that does not evaluate"),
            ]
            let alphaDelta = form.library(
                .molecules,
                "alpha-delta",
                commit: commit,
                dependencies: [form.slug(.atoms, "alpha")],
                products: ["Alpha Delta"],
                targets: ["Alpha Delta"],
                types: ["Alpha.Delta"]
            )
            var alphaGamma = form.library(
                .compositions,
                "alpha-gamma",
                commit: commit,
                dependencies: [form.slug(.atoms, "alpha"), form.slug(.compositions, "gamma")],
                products: ["Alpha Gamma"],
                targets: ["Alpha Gamma"],
                types: []
            )
            alphaGamma.members.append(
                .init(
                    package: form.package(.compositions, "alpha-gamma"),
                    target: "Alpha Gamma",
                    owner: "Alpha",
                    isInExtension: true,
                    name: "gamma",
                    file: "Sources/Alpha Gamma/Alpha+Gamma.swift"
                )
            )
            var zeta = form.library(
                .molecules,
                "zeta",
                commit: commit,
                dependencies: [form.slug(.atoms, "alpha")],
                products: ["Zeta", "Zed"],
                targets: ["Zeta", "Zeta Extra", "Zeta Inner"],
                types: ["Zeta"]
            )
            let package: Census.Package.ID = form.package(.molecules, "zeta")
            zeta.requirements += [
                .init(package: package, target: "Zeta", kind: .target, name: "Zeta Inner"),
                .init(package: package, target: "Zeta Inner", name: "Tau", provider: .init(form.identity(.atoms, "tau"))),
                .init(package: package, target: "Zeta Extra", name: "Alpha", provider: .init(form.identity(.atoms, "alpha"))),
                .init(package: package, target: "Zeta Extra", name: "Tau", provider: .init(form.identity(.atoms, "tau"))),
                .init(package: package, target: "Zeta Extra", name: "Pi", provider: .init(form.identity(.atoms, "pi"))),
                .init(package: package, target: "Zeta Extra", name: "Rho", provider: .init(form.identity(.atoms, "rho")), traits: ["Rho"]),
            ]
            let kappa = form.library(
                .molecules,
                "kappa",
                commit: commit,
                dependencies: [form.slug(.molecules, "zeta")],
                products: ["Kappa"],
                targets: ["Kappa", "Kappa Small Primitive", "Kappa Dublin Core"],
                types: ["Kappa", "Kappa.Small"]
            )
            return .init(
                name: "unsound",
                at: .init(secondsSinceUnixEpoch: 1_795_086_400),
                revisions: [alpha, beta, gamma, alphaDelta, alphaGamma, zeta, kappa] + form.governing(at: commit)
            )
        }

        /// The `.github` repositories of the invented fleets' three organizations, each stating its layer.
        public static func organizations(at commit: Git.Object.ID) -> [Census.Revision.Facts] {
            Census.Laws.Form.organizations.governing(at: commit)
        }

        /// The reading with `organization`'s own `.github` repository stating `layer`, in place of the one it holds.
        public func governed(by organization: GitHub.Owner.Login, layer: Census.Layer?) -> Self {
            var reading = self
            let github = Census.Revision.Facts.governing(organization, layer: layer)
            reading.revisions.removeAll { $0.revision.repository.id == github.revision.repository.id }
            reading.revisions.append(github)
            return reading
        }
    }

    extension Census.Run.Reading {
        /// What the rules find in ``Census/Run/Reading/unsound``, and its kind packages.
        public enum Unsound {}

        /// The kind packages of ``Census/Run/Reading/sound``.
        public enum Sound {}
    }

    extension Census.Run.Reading.Unsound {
        /// What the rules find in ``Census/Run/Reading/unsound``, in the order the rules and their answers give.
        public static var findings: [Census.Finding] { findings(in: .organizations) }

        /// What the rules find in ``Census/Run/Reading/unsound(in:)``, in the order the rules and their answers give: what they find in
        /// ``Census/Run/Reading/unsound``, of the same packages under the names `form` gives them.
        public static func findings(in form: Census.Laws.Form) -> [Census.Finding] {
            let findings: [Census.Finding] = [
                .init(rule: .layerDirection, package: form.package(.molecules, "alpha-beta"), detail: form.identity(.compositions, "gamma")),
                .init(rule: .packageCycle, package: form.package(.atoms, "alpha"), detail: form.package(.molecules, "alpha-beta").underlying),
                .init(rule: .packageCycle, package: form.package(.compositions, "gamma"), detail: form.package(.atoms, "alpha").underlying),
                .init(rule: .packageCycle, package: form.package(.molecules, "alpha-beta"), detail: form.package(.atoms, "alpha").underlying),
                .init(rule: .duplicatePath, package: form.package(.compositions, "gamma"), detail: "Alpha.Beta"),
                .init(rule: .kindPackage, package: form.package(.molecules, "alpha-delta"), detail: form.package(.atoms, "alpha").underlying),
                .init(rule: .gluePackage, package: form.package(.compositions, "alpha-gamma"), detail: "alphagamma"),
                .init(
                    rule: .unreadManifest,
                    package: .init("\(form.package(.compositions, "gamma"))/Broken"),
                    detail: "invented: the manifest does not evaluate"
                ),
                .init(rule: .layerPlacement, package: form.package(.compositions, "gamma"), detail: "atoms"),
            ]
            switch form {
            case .organizations: return findings
            case .one, .both: return Census.Rule.allCases.flatMap { rule in Census.Rule.ordered(findings.filter { $0.rule == rule }) }
            }
        }

        /// The kind packages of ``Census/Run/Reading/unsound`` and where each stands.
        public static var kinds: [Census.Kind] { kinds(in: .organizations) }

        /// The kind packages of ``Census/Run/Reading/unsound(in:)`` and where each stands.
        public static func kinds(in form: Census.Laws.Form) -> [Census.Kind] {
            [
                .init(package: form.package(.molecules, "alpha-beta"), parent: form.package(.atoms, "alpha"), standing: .cycle),
                .init(package: form.package(.molecules, "alpha-delta"), parent: form.package(.atoms, "alpha"), standing: .fold, round: 1),
            ]
        }
    }

    extension Census.Run.Reading.Sound {
        /// The kind packages of ``Census/Run/Reading/sound`` and where each stands: none can fold.
        public static var kinds: [Census.Kind] { kinds(in: .organizations) }

        /// The kind packages of ``Census/Run/Reading/sound(in:)`` and where each stands, by package in the order of their bytes.
        public static func kinds(in form: Census.Laws.Form) -> [Census.Kind] {
            let kinds: [Census.Kind] = [
                .init(package: form.package(.compositions, "eta-theta"), parent: form.package(.atoms, "eta"), standing: .layer),
                .init(package: form.package(.molecules, "alpha-beta"), parent: form.package(.atoms, "alpha"), standing: .cycle),
            ]
            switch form {
            case .organizations: return kinds
            case .one, .both: return kinds.reversed()
            }
        }

    }
#endif
