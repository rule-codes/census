#if Inventory
    public import Census
    public import GitHub
    import IETF_RFC_3339
    import JSON
    import Tagged
    import Time

    extension Census.Sweep.Plan {
        public init(parsing bytes: [Swift.UInt8], organization: GitHub.Owner.Login) throws(Census.Inventory.Error) {
            let record: JSON
            do throws(JSON.Error) {
                record = try JSON.parse(Swift.String(decoding: bytes, as: Swift.UTF8.self))
            } catch {
                throw .sweep("\(error)")
            }
            guard record.isObject else { throw .sweep("not an object") }
            let named = Swift.String(record["kind"])
            guard let kind = Census.Check.Kind.allCases.first(where: { $0.description == named }), kind.isPlatform else {
                throw .sweep("no platform this census knows: \(named)")
            }
            let run = Swift.String(record["run"])
            guard !run.isEmpty else { throw .sweep("no run") }
            let started: Time.Instant
            do throws(IETF.RFC.`3339`.DateTime.Error) {
                started = Time.Instant(try IETF.RFC.`3339`.DateTime(Swift.String(record["started"])))
            } catch {
                throw .sweep("started is no RFC 3339 time: \(error)")
            }
            let owners = record["owners"]
            var parts: [Census.Sweep.Plan.Part] = []
            for part in record["parts"].array ?? [] {
                let id = Swift.String(part["id"])
                guard !id.isEmpty else { throw .sweep("a part has no id") }
                let repositories: [Census.Repository.ID] = (part["tested"].array ?? []).compactMap { test in
                    Census.Sweep.repository(Swift.String(test), owner: Swift.String(owners[Swift.String(test)]))
                }
                parts.append(.init(id: id, repositories: repositories))
            }
            self.init(kind: kind, run: run, started: started, parts: parts)
        }
    }
#endif
