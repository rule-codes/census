#if Reader
    public import Census
    public import File_System
    internal import YAML

    extension Census.Revision.Metadata {
        /// What the text of a `.github/metadata.yaml` states: its `class:`. Every other key is another reader's. The
        /// text is read by rule.codes' YAML package; what that package refuses, and a word that is no class, leaves the
        /// metadata unread, with why.
        public init(yaml text: Swift.String) {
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
            for entry in entries {
                guard case .scalar(let key) = graph[entry.key]?.kind, ["class", "layer"].contains(key) else { continue }
                guard case .scalar(let value) = graph[entry.value]?.kind else {
                    self.init(unread: "\(key) holds no word")
                    return
                }
                stated[key] = value
            }
            self.init()
            if let word = stated["class"] {
                guard let named = Census.Repository.Class(rawValue: word) else {
                    self.init(unread: "\(word) is no class")
                    return
                }
                self.class = named
            } else if let word = stated["layer"] {
                // The retired `layer:`, read as the class it maps to while the fleet's metadata still states it. This
                // branch is removed once every metadata.yaml states its class.
                guard let named = Census.Repository.Class(layer: word) else {
                    self.init(unread: "\(word) is no layer")
                    return
                }
                self.class = named
            }
        }
    }

    extension Census.Repository.Class {
        /// The class a metadata that states the retired `layer:` and no class has; none for a word that was no layer.
        /// Removed once every metadata.yaml states its class.
        init?(layer word: Swift.String) {
            switch word {
            case "atoms", "molecules": self = .atom
            case "standards": self = .standard
            case "compositions": self = .composition
            case "control": self = .control
            case "fork": self = .fork
            default: return nil
            }
        }
    }

    extension Census.Revision.Metadata {
        /// What the `.github/metadata.yaml` of the checkout at `directory` states; nothing when it has none. This blocks
        /// on the file system.
        public init(checkout directory: File.Directory) {
            self.init(at: "\(directory)")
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
