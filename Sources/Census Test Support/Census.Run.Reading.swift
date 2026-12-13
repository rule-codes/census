#if Store && Rules
    public import Census
    import Git
    import GitHub
    import Package
    import Package_Manager_Model
    import Path
    import Tagged
    import Text
    import Time
    import Version

    extension Census.Run.Reading {
        public static var sound: Self {
            var alpha = Census.Laws.library(
                .atom,
                "alpha",
                products: ["Alpha", "Alpha Test Support"],
                targets: ["Alpha", "Alpha Test Support"],
                types: ["Alpha", "Alpha.Kappa"]
            )
            alpha.declarations.append(
                .init(
                    package: Census.Laws.package("alpha"),
                    target: "Alpha Test Support",
                    path: "Gamma",
                    file: "Sources/Alpha Test Support/Gamma.swift"
                )
            )
            var beta = Census.Laws.library(
                .atom,
                "alpha-beta",
                dependencies: [Census.Laws.slug("alpha"), Census.Laws.slug("eta")],
                products: ["Alpha Beta"],
                targets: ["Alpha Beta"],
                types: ["Alpha.Beta"]
            )
            beta.declarations += [
                .init(
                    package: Census.Laws.package("alpha-beta"),
                    target: "Alpha Beta",
                    path: "Gamma",
                    access: .internal,
                    file: "Sources/Alpha Beta/Gamma.swift"
                ),
                .init(
                    package: Census.Laws.package("alpha-beta"),
                    target: "Alpha Beta Tests",
                    path: "Gamma",
                    file: "Tests/Alpha Beta Tests/Gamma.swift"
                ),
            ]
            var gamma = Census.Laws.library(
                .composition,
                "gamma",
                dependencies: [Census.Laws.slug("alpha"), Census.Laws.slug("alpha-beta")],
                products: ["Gamma", "Gamma Words"],
                targets: ["Gamma", "Gamma Words"],
                types: ["Gamma"]
            )
            gamma.imports.append(.init(package: Census.Laws.package("gamma"), target: "Gamma", module: "AppKit"))
            var delta = Census.Revision.Facts.invented(
                organization: "invented",
                name: "delta",
                dependencies: [Census.Laws.slug("gamma")],
                products: ["Other"],
                targets: ["Delta", "Delta Core"],
                types: ["Delta", "Gamma"]
            )
            delta.products.append(
                .init(package: "invented/delta", name: "delta-tool", kind: .executable, targets: ["Delta"])
            )
            delta.failures.append(.init(package: "invented/delta/Broken", reason: "invented: the manifest does not evaluate"))
            let benchmarks: Census.Package.ID = .init("\(Census.Laws.package("gamma"))/Benchmarks")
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
            let eta = Census.Laws.library(
                .atom,
                "eta",
                dependencies: [Census.Laws.slug("alpha")],
                products: ["Eta"],
                targets: ["Eta"],
                types: ["Eta"]
            )
            let mu = Census.Laws.library(
                .composition,
                "mu",
                dependencies: [.init(owner: "invented", name: "outside")],
                products: ["Mu"],
                targets: ["Mu"],
                types: ["Mu"]
            )
            let theta = Census.Laws.library(
                .composition,
                "eta-theta",
                dependencies: [Census.Laws.slug("eta"), Census.Laws.slug("mu")],
                products: ["Eta Theta"],
                targets: ["Eta Theta"],
                types: ["Eta.Theta"]
            )
            return .init(
                name: "sound",
                at: .init(secondsSinceUnixEpoch: 1_795_000_000),
                revisions: [alpha, beta, gamma, delta, eta, mu, theta]
            )
        }

        public static var unsound: Self {
            let commit = Git.Object.ID.invented(2)
            let alpha = Census.Laws.library(
                .atom,
                "alpha",
                commit: commit,
                dependencies: [Census.Laws.slug("alpha-beta")],
                products: ["Alpha"],
                targets: ["Alpha", "Alpha Core"],
                types: ["Alpha"]
            )
            let beta = Census.Laws.library(
                .atom,
                "alpha-beta",
                commit: commit,
                dependencies: [Census.Laws.slug("alpha"), Census.Laws.slug("gamma")],
                products: ["Beta"],
                targets: ["Beta", "Beta Shared"],
                types: ["Alpha.Beta"]
            )
            var gamma = Census.Laws.library(
                .composition,
                "gamma",
                commit: commit,
                dependencies: [Census.Laws.slug("alpha")],
                products: ["Gamma"],
                targets: ["Gamma"],
                types: ["Gamma", "Alpha.Beta"]
            )
            gamma.failures += [
                .init(package: .init("\(Census.Laws.package("gamma"))/Broken"), reason: "invented: the manifest does not evaluate"),
                .init(package: .init("\(Census.Laws.package("gamma"))/Tests/Fixture"), reason: "invented: a fixture that does not evaluate"),
            ]
            let alphaDelta = Census.Laws.library(
                .atom,
                "alpha-delta",
                commit: commit,
                dependencies: [Census.Laws.slug("alpha")],
                products: ["Alpha Delta"],
                targets: ["Alpha Delta"],
                types: ["Alpha.Delta"]
            )
            var alphaGamma = Census.Laws.library(
                .composition,
                "alpha-gamma",
                commit: commit,
                dependencies: [Census.Laws.slug("alpha"), Census.Laws.slug("gamma")],
                products: ["Alpha Gamma"],
                targets: ["Alpha Gamma"],
                types: []
            )
            alphaGamma.members.append(
                .init(
                    package: Census.Laws.package("alpha-gamma"),
                    target: "Alpha Gamma",
                    owner: "Alpha",
                    isInExtension: true,
                    name: "gamma",
                    file: "Sources/Alpha Gamma/Alpha+Gamma.swift"
                )
            )
            var zeta = Census.Laws.library(
                .atom,
                "zeta",
                commit: commit,
                dependencies: [Census.Laws.slug("alpha"), Census.Laws.slug("secret")],
                products: ["Zeta", "Zed"],
                targets: ["Zeta", "Zeta Extra", "Zeta Inner"],
                types: ["Zeta"]
            )
            let package: Census.Package.ID = Census.Laws.package("zeta")
            zeta.requirements += [
                .init(package: package, target: "Zeta", kind: .target, name: "Zeta Inner"),
                .init(package: package, target: "Zeta Inner", name: "Tau", provider: .init(Census.Laws.identity("tau"))),
                .init(package: package, target: "Zeta Extra", name: "Alpha", provider: .init(Census.Laws.identity("alpha"))),
                .init(package: package, target: "Zeta Extra", name: "Tau", provider: .init(Census.Laws.identity("tau"))),
                .init(package: package, target: "Zeta Extra", name: "Pi", provider: .init(Census.Laws.identity("pi"))),
                .init(package: package, target: "Zeta Extra", name: "Rho", provider: .init(Census.Laws.identity("rho")), traits: ["Rho"]),
            ]
            let kappa = Census.Laws.library(
                .atom,
                "kappa",
                commit: commit,
                dependencies: [Census.Laws.slug("zeta")],
                products: ["Kappa"],
                targets: ["Kappa", "Kappa Small Primitive", "Kappa Dublin Core"],
                types: ["Kappa", "Kappa.Small"]
            )
            return .init(
                name: "unsound",
                at: .init(secondsSinceUnixEpoch: 1_795_086_400),
                revisions: [alpha, beta, gamma, alphaDelta, alphaGamma, zeta, kappa]
            )
        }
    }
#endif
