#if Reader
    public import Census
    public import File_System
    internal import GitHub
    internal import Tagged
    internal import YAML
    internal import YAML_Org_YAML

    extension Census.Revision.Metadata {
        /// What the text of a `.github/metadata.yaml` states: its `layer:`, its `class:` and, with `pre-institute`, its
        /// `destination:`. Every other key is another reader's. The text is read by the Institute's YAML package; what
        /// that package refuses, and a word that is no layer or no class, leaves the metadata unread, with why.
        init(yaml text: Swift.String) {
            let stream: YAML.Serialization.Stream
            do throws(YAML.Parse.Error) {
                stream = try YAML.Parse.events(text)
            } catch {
                self.init(unread: "\(error)")
                return
            }
            let graph: YAML.Representation.Graph
            do throws(YAML.Compose.Error) {
                graph = try YAML.Compose.graph(from: stream, schema: .failsafe)
            } catch {
                self.init(unread: "\(error)")
                return
            }
            guard case .mapping(let entries) = graph[graph.root]?.kind else {
                self.init(unread: "the document is no mapping")
                return
            }
            var stated: [Swift.String: Swift.String] = [:]
            var governs: [GitHub.Owner.Login] = []
            for entry in entries {
                if case .scalar("governs") = graph[entry.key]?.kind {
                    guard case .sequence(let items) = graph[entry.value]?.kind else {
                        self.init(unread: "governs holds no list")
                        return
                    }
                    for item in items {
                        guard case .scalar(let organization) = graph[item]?.kind, !organization.isEmpty else {
                            self.init(unread: "governs holds what is no organization")
                            return
                        }
                        governs.append(.init(organization))
                    }
                    continue
                }
                guard case .scalar(let key) = graph[entry.key]?.kind, ["layer", "class", "destination"].contains(key) else { continue }
                guard case .scalar(let value) = graph[entry.value]?.kind else {
                    self.init(unread: "\(key) holds no word")
                    return
                }
                stated[key] = value
            }
            self.init(governs: governs)
            if let word = stated["layer"] {
                guard let layer = Census.Layer(rawValue: word) else {
                    self.init(unread: "\(word) is no layer")
                    return
                }
                self.layer = layer
            }
            let destination = stated["destination"].map { GitHub.Owner.Login($0) }
            if let word = stated["class"] {
                guard let name = Census.Repository.Word(rawValue: word) else {
                    self.init(unread: "\(word) is no class")
                    return
                }
                guard let stated = Census.Repository.Class(name, destination: destination) else {
                    self.init(unread: "a destination is stated with pre-institute, and only with it")
                    return
                }
                self.class = stated
            } else if destination != nil {
                self.init(unread: "a destination is stated with pre-institute, and only with it")
            }
        }
    }

    extension Census.Revision.Metadata {
        /// What the `.github/metadata.yaml` of the checkout at `directory` states; nothing when it has none. This blocks
        /// on the file system.
        public init(checkout directory: File.Directory) {
            self.init(at: "\(directory)")
        }

        @available(*, deprecated, message: "rewrite: Census.Revision.Metadata(checkout: try File.Directory(validating: $0))")
        public init(checkout directory: Swift.String) {
            self.init(at: directory)
        }

        init(at directory: Swift.String) {
            guard let text = Census.Reader.Discovery.text(at: directory + "/.github/metadata.yaml") else {
                self.init()
                return
            }
            self.init(yaml: text)
        }
    }
#endif
