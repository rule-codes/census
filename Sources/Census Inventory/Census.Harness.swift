#if Inventory
    import Cardinal
    public import Census
    import Git
    public import GitHub
    import IETF_RFC_3339
    import JSON
    import Tagged
    import Time

    extension Census.Harness {
        public init(parsing bytes: [Swift.UInt8], organization: GitHub.Owner.Login) throws(Census.Inventory.Error) {
            let record: JSON
            do throws(JSON.Error) {
                record = try JSON.parse(Swift.String(decoding: bytes, as: Swift.UTF8.self))
            } catch {
                throw .harness("\(error)")
            }
            guard record.isObject else { throw .harness("not an object") }
            let tool = Swift.String(record["tool"])
            guard !tool.isEmpty else { throw .harness("no tool") }
            let run = Swift.String(record["run"])
            guard !run.isEmpty else { throw .harness("no run") }
            let at: Time.Instant
            do throws(IETF.RFC.`3339`.DateTime.Error) {
                at = Time.Instant(try IETF.RFC.`3339`.DateTime(Swift.String(record["started"])))
            } catch {
                throw .harness("started is no RFC 3339 time: \(error)")
            }
            let results: [Census.Harness.Result] = (record["repositories"].array ?? []).compactMap { entry in
                let name = Swift.String(entry["name"])
                let verdict = Swift.String(entry["verdict"])
                guard
                    !verdict.isEmpty,
                    let repository = Census.Sweep.repository(name, owner: Swift.String(entry["owner"]), organization: organization),
                    let head = Git.Object.ID(rawValue: Swift.String(entry["sha"]))
                else { return nil }
                return .init(
                    repository: repository,
                    head: head,
                    tool: tool,
                    verdict: verdict,
                    reason: Swift.String(entry["reason"]),
                    before: Census.Sweep.cardinal(entry["before"]) ?? 0,
                    after: Census.Sweep.cardinal(entry["after"]) ?? 0,
                    run: run,
                    at: at
                )
            }
            self.init(tool: tool, run: run, rule: Swift.String(record["rule"]), at: at, results: results)
        }
    }
#endif
