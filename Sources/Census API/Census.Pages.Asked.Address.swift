#if IETF_RFC_9110
    import Census
    import GitHub
    import Operation
    import Tagged

    extension Census.Pages.Asked {
        struct Address {
            var segments: [Swift.String]
            var parameters: [(Swift.String, Swift.String)]

            init(_ segments: [Swift.String], _ parameters: [(Swift.String, Swift.String?)] = []) {
                self.segments = segments
                self.parameters = parameters.compactMap { name, value in
                    guard let value, !value.isEmpty else { return nil }
                    return (name, value)
                }
            }
        }
    }

    extension Census.Pages.Asked {
        static let repositories = Swift.String(Census.Pages.root.dropFirst())

        static let packages = Swift.String(Census.Pages.catalogue.dropFirst())

        static func segments(_ repository: Census.Repository.ID) -> [Swift.String] {
            repository.underlying.split(separator: "/", omittingEmptySubsequences: false).map(Swift.String.init)
        }

        var address: Address? {
            let root = Self.repositories
            let catalogue = Self.packages
            switch call {
            case .worklist(let asked):
                return Address([root] + (asked.input.repository.map(Self.segments) ?? []), [("run", asked.input.run.map(\.underlying.description))])

            case .findings(let asked):
                return Address([root, "findings"], [("run", asked.input.run.map(\.underlying.description)), ("rule", asked.input.rule.map(Census.Pages.slug))])

            case .runs:
                return Address([root, "runs"])

            case .checks(let asked):
                return Address(
                    [root, "checks"],
                    [("repository", asked.input.repository?.underlying), ("kind", asked.input.kind?.rawValue), ("state", asked.input.state?.rawValue)]
                )

            case .lint(let asked):
                return Address([root, "lint"], [("repository", asked.input.repository?.underlying), ("tool", asked.input.tool?.rawValue)])

            case .rules(let asked):
                return Address(
                    [root, "rules"],
                    [("repository", asked.input.repository?.underlying), ("tool", asked.input.tool?.rawValue), ("rule", asked.input.rule)]
                )

            case .sweeps(let asked):
                return Address([root, "sweeps"], [("kind", asked.input.kind?.rawValue), ("sweep", asked.input.sweep.map(\.underlying.description))])

            case .plans:
                return nil

            case .harness(let asked):
                return Address([root, "harness"], [("repository", asked.input.repository?.underlying), ("tool", asked.input.tool)])

            case .traits(let asked):
                return Address([root, "traits"], [("repository", asked.input.repository.underlying), ("run", asked.input.run.map(\.underlying.description))])

            case .burden(let asked):
                return Address([root, "burden"], [("repository", asked.input.repository?.underlying), ("run", asked.input.run.map(\.underlying.description))])

            case .counts(let asked):
                return Address([root, "counts"], [("repository", asked.input.repository?.underlying)])

            case .ready(let asked):
                return Address([root, "ready"], [("repository", asked.input.repository?.underlying)])

            case .results(let asked):
                return Address([root, "results"], [("repository", asked.input.repository.underlying), ("kind", asked.input.kind?.rawValue)])

            case .days(let asked):
                return Address([root, "days"], [("repository", asked.input.repository.underlying), ("kind", asked.input.kind?.rawValue)])

            case .catalogue(let asked):
                return Address(
                    [catalogue],
                    [
                        ("organization", organization?.underlying),
                        ("class", asked.input.stated?.description),
                        ("name", asked.input.name),
                        ("platform", platform?.rawValue),
                        ("sort", order?.rawValue),
                    ]
                )

            case .entry(let asked):
                return Address([catalogue] + Self.segments(asked.input.repository))

            case .status:
                return Address([catalogue, "status"])

            case .placement(let asked):
                guard asked.input.repository == nil else { return nil }
                return Address([root, "placement"], [("owner", asked.input.owner?.underlying)])

            case .thinning(let asked):
                return Address([root, "thinning"], [("run", asked.input.run.map(\.underlying.description)), ("repository", asked.input.repository?.underlying)])

            case .shapes(let asked):
                return Address([root, "shapes"], [("run", asked.input.run.map(\.underlying.description)), ("repository", asked.input.repository?.underlying)])

            case .locks(let asked):
                return Address([root, "locks"], [("run", asked.input.run.map(\.underlying.description)), ("repository", asked.input.repository?.underlying)])

            case .namesakes(let asked):
                return Address([root, "namesakes"], [("run", asked.input.run.map(\.underlying.description)), ("atom", asked.input.atom?.underlying)])

            case .settled(let asked):
                return Address([root, "settled"], [("run", asked.input.run.map(\.underlying.description)), ("repository", asked.input.repository?.underlying)])

            case .roles(let asked):
                return Address([root, "roles"], [("run", asked.input.run.map(\.underlying.description)), ("role", asked.input.role)])

            case .symbols(let asked):
                return Address([catalogue] + Self.segments(asked.input.repository) + ["interface"])

            case .coverage(let asked):
                return Address([catalogue] + Self.segments(asked.input.repository) + ["coverage"])

            case .conformances(let asked):
                return Address([catalogue] + Self.segments(asked.input.repository) + ["conformances"])

            case .unused(let asked):
                return Address([catalogue] + Self.segments(asked.input.repository) + ["unused"])
            }
        }
    }
#endif
