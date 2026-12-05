#if Inventory
    import Cardinal
    public import Census
    import Git
    public import GitHub
    import IETF_RFC_3339
    import JSON
    import Tagged
    import Time

    extension Census.Sweep {
        /// The sweep the record in `bytes` holds: a JSON object with its `platform`, its `run`'s address, the RFC 3339
        /// time it `finished`, its `results` and, on some Linux sweeps, its `lint.results`. A result names a repository
        /// of `organization` by its bare name. Kept are the results whose `state` is one of ``Census/Check/State``
        /// (green, red, excepted, notbuilt, notrun) and whose `sha` is a commit, and the lint results that were
        /// `measured`; any other, an unknown state included, is left out. A platform this census
        /// does not know, a missing `run`, and a `finished` that is no RFC 3339 time are errors.
        public init(parsing bytes: [Swift.UInt8], organization: GitHub.Owner.Login) throws(Census.Inventory.Error) {
            let record: JSON
            do throws(JSON.Error) {
                record = try JSON.parse(Swift.String(decoding: bytes, as: Swift.UTF8.self))
            } catch {
                throw .sweep("\(error)")
            }
            guard record.isObject else { throw .sweep("not an object") }
            let platform = Swift.String(record["platform"])
            guard let kind = Census.Check.Kind(rawValue: platform) else { throw .sweep("no platform this census knows: \(platform)") }
            let run = Swift.String(record["run"])
            guard !run.isEmpty else { throw .sweep("no run") }
            let at: Time.Instant
            do throws(IETF.RFC.`3339`.DateTime.Error) {
                at = Time.Instant(try IETF.RFC.`3339`.DateTime(Swift.String(record["finished"])))
            } catch {
                throw .sweep("finished is no RFC 3339 time: \(error)")
            }
            func repository(_ result: JSON) -> Census.Repository.ID? {
                let name = Swift.String(result["name"])
                return name.isEmpty ? nil : .init("\(organization.underlying)/\(name)")
            }
            let checks: [Census.Check] = (record["results"].array ?? []).compactMap { result in
                guard
                    let repository = repository(result),
                    let head = Git.Object.ID(rawValue: Swift.String(result["sha"])),
                    let state = Census.Check.State(rawValue: Swift.String(result["state"]))
                else { return nil }
                return .init(
                    repository: repository,
                    head: head,
                    kind: kind,
                    state: state,
                    detail: Swift.String(result["detail"]),
                    run: run,
                    at: at
                )
            }
            let lint: [Census.Lint] = (record["lint"]["results"].array ?? []).flatMap { result -> [Census.Lint] in
                guard
                    Swift.Bool(result["measured"]) == true,
                    let repository = repository(result),
                    let head = Git.Object.ID(rawValue: Swift.String(result["sha"]))
                else { return [] }
                return Census.Lint.Tool.allCases.compactMap { tool in
                    guard let findings = Swift.Int(result["findings"][tool.rawValue]).flatMap(Swift.UInt.init(exactly:)) else {
                        return nil
                    }
                    return .init(repository: repository, head: head, tool: tool, findings: Cardinal(findings), run: run, at: at)
                }
            }
            self.init(kind: kind, run: run, at: at, checks: checks, lint: lint)
        }
    }
#endif
