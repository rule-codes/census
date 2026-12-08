#if Reader
    public import Census
    internal import GitHub
    internal import Tagged
    internal import YAML

    extension Census.Placement.Owners {
        /// The owners the text of a `.github/metadata.yaml` states under `places:`: a mapping whose `organizations` and
        /// `accounts` each hold a list of logins. Every other key is another reader's. Text that states no `places:`
        /// states no owner; text the Institute's YAML package refuses, and a `places:` of another shape, is an error
        /// that says why.
        public init(yaml text: Swift.String) throws(Census.Reader.Error) {
            let graph: YAML.Representation.Graph
            do {
                graph = try YAML.Compose.graph(from: try YAML.Parse.events(text), schema: .failsafe)
            } catch {
                throw .metadata("the metadata cannot be read: \(error)")
            }
            guard case .mapping(let entries) = graph[graph.root]?.kind else { throw .metadata("the metadata is no mapping") }
            var organizations: [GitHub.Owner.Login] = []
            var accounts: [GitHub.Owner.Login] = []
            for entry in entries {
                guard case .scalar("places") = graph[entry.key]?.kind else { continue }
                guard case .mapping(let lists) = graph[entry.value]?.kind else { throw .metadata("places holds no mapping") }
                for list in lists {
                    guard case .scalar(let key) = graph[list.key]?.kind, key == "organizations" || key == "accounts" else {
                        throw .metadata("places holds what is neither organizations nor accounts")
                    }
                    guard case .sequence(let items) = graph[list.value]?.kind else { throw .metadata("places' \(key) holds no list") }
                    for item in items {
                        guard case .scalar(let login) = graph[item]?.kind, !login.isEmpty else {
                            throw .metadata("places' \(key) holds what is no login")
                        }
                        if key == "organizations" { organizations.append(.init(login)) } else { accounts.append(.init(login)) }
                    }
                }
            }
            self.init(organizations: organizations, accounts: accounts)
        }
    }
#endif
