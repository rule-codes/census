#if Store && Rules
    import Census
    import GitHub
    import Package
    import Tagged
    import Time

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

    extension Census.Revision.Facts {
        /// An invented library `rule-codes/<name>` with `targets`, a library for each of `products` (by default one for
        /// each target), and each target in `gated` wholly behind the traits it names, which the package declares.
        static func library(
            _ name: GitHub.Repository.Name,
            targets: [Package::Package.Target.Name],
            products: [Package::Package.Product.Name]? = nil,
            gated: [Package::Package.Target.Name: [String]]
        ) -> Self {
            var facts = Self.invented(
                organization: "rule-codes",
                name: name,
                products: products ?? targets.map { .init($0.underlying) },
                targets: targets,
                types: []
            )
            let package = facts.packages[0].id
            facts.targets = facts.targets.map { target in
                guard let traits = gated[target.name] else { return target }
                return .init(package: target.package, name: target.name, kind: target.kind, path: target.path, gates: traits, reads: traits)
            }
            facts.traits += Set(gated.values.flatMap { $0 }).sorted().map { .init(package: package, name: $0) }
            return facts
        }

        /// An invented package `rule-codes/<name>` whose first target takes `product` of `provider`, asking it for
        /// `traits`, and that depends on each repository of `above` in rule-codes as well.
        static func consumer(
            _ name: GitHub.Repository.Name,
            takes product: String,
            of provider: Self,
            asking traits: [String],
            above: [GitHub.Repository.Name] = []
        ) -> Self {
            var facts = Self.invented(
                organization: "rule-codes",
                name: name,
                dependencies: above.map { .init(owner: "rule-codes", name: $0) },
                products: [.init(name.underlying)],
                targets: [.init(name.underlying)],
                types: []
            )
            let package = facts.packages[0].id
            let identity = provider.packages[0].name.underlying
            facts.dependencies.append(
                .init(package: package, identity: .init(identity), location: "https://github.com/rule-codes/\(identity).git", traits: traits)
            )
            facts.requirements.append(.init(package: package, target: .init(name.underlying), name: product, provider: .init(identity)))
            return facts
        }
    }
#endif
