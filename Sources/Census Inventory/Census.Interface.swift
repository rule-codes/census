#if Inventory
    public import Census
    import Git
    import IETF_RFC_3339
    import JSON
    import Tagged
    import Time

    extension Census.Interface {
        public init(parsing bytes: [Swift.UInt8]) throws(Census.Inventory.Error) {
            let record: JSON
            do throws(JSON.Error) {
                record = try JSON.parse(Swift.String(decoding: bytes, as: Swift.UTF8.self))
            } catch {
                throw .interface("\(error)")
            }
            guard record.isObject else { throw .interface("not an object") }
            let repository = Swift.String(record["repository"])
            guard repository.split(separator: "/").count == 2 else { throw .interface("no repository as owner/name") }
            guard let head = Git.Object.ID(rawValue: Swift.String(record["sha"])) else { throw .interface("no sha") }
            let run = Swift.String(record["run"])
            guard !run.isEmpty else { throw .interface("no run") }
            let at: Time.Instant
            do throws(IETF.RFC.`3339`.DateTime.Error) {
                at = Time.Instant(try IETF.RFC.`3339`.DateTime(Swift.String(record["started"])))
            } catch {
                throw .interface("started is no RFC 3339 time: \(error)")
            }
            let symbols: [Census.Interface.Symbol] = (record["modules"].array ?? []).flatMap { module in
                let name = Swift.String(module["module"])
                return (module["symbols"].array ?? []).compactMap { symbol -> Census.Interface.Symbol? in
                    let path = Swift.String(symbol["name"])
                    guard !name.isEmpty, !path.isEmpty else { return nil }
                    return .init(
                        module: name,
                        kind: Swift.String(symbol["kind"]),
                        name: path,
                        declaration: Swift.String(symbol["declaration"]),
                        conformances: (symbol["conformances"].array ?? []).map { Swift.String($0) }
                    )
                }
            }
            self.init(
                repository: .init(repository),
                head: head,
                platform: Swift.String(record["platform"]),
                run: run,
                at: at,
                symbols: symbols
            )
        }
    }
#endif
