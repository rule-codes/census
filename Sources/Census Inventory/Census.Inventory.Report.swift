#if Inventory
    import Cardinal
    public import Census
    import Git
    import Path
    import IETF_RFC_3339
    import JSON
    import Tagged
    import Time

    extension Census.Inventory {
        struct Report {
            let repository: Census.Repository.ID
            let head: Git.Object.ID
            let platform: Swift.String
            let run: Swift.String
            let at: Time.Instant
            let lines: [JSON]
            let package: JSON

            init(parsing bytes: [Swift.UInt8]) throws(Census.Inventory.Error) {
                let record: JSON
                do throws(JSON.Error) {
                    record = try JSON.parse(Swift.String(decoding: bytes, as: Swift.UTF8.self))
                } catch {
                    throw .report("\(error)")
                }
                guard record.isObject else { throw .report("not an object") }
                let repository = Swift.String(record["repository"])
                guard repository.split(separator: "/").count == 2 else { throw .report("no repository as owner/name") }
                guard let head = Git.Object.ID(rawValue: Swift.String(record["sha"])) else { throw .report("no sha") }
                let run = Swift.String(record["run"])
                guard !run.isEmpty else { throw .report("no run") }
                do throws(IETF.RFC.`3339`.DateTime.Error) {
                    at = Time.Instant(try IETF.RFC.`3339`.DateTime(Swift.String(record["started"])))
                } catch {
                    throw .report("started is no RFC 3339 time: \(error)")
                }
                let all = record["lines"].array ?? []
                guard let package = all.last(where: { !$0["package"].isNull }) else { throw .report("no line for the package") }
                self.repository = .init(repository)
                self.head = head
                self.platform = Swift.String(record["platform"])
                self.run = run
                self.lines = all.filter { $0["package"].isNull }
                self.package = package
            }
        }
    }

    extension Census.Inventory.Report {
        static func state(of report: Self) throws(Census.Inventory.Error) -> Census.Check.State {
            guard let state = Census.Check.State(rawValue: Swift.String(report.package["state"])), state.isVerdict else {
                throw .report("the package's state is not green, red, excepted, empty or offplatform")
            }
            return state
        }

        static func number(_ json: JSON) -> Swift.Int { Swift.Int(json) ?? 0 }

        static func path(_ json: JSON) -> Path? {
            do throws(Path.Error) {
                return try Path(validating: Swift.String(json))
            } catch {
                return nil
            }
        }
    }

    extension Census.Coverage {
        public init(parsing bytes: [Swift.UInt8]) throws(Census.Inventory.Error) {
            let report = try Census.Inventory.Report(parsing: bytes)
            let state = try Census.Inventory.Report.state(of: report)
            let functions = report.lines.compactMap { line -> Census.Coverage.Function? in
                let target = Swift.String(line["target"])
                guard !target.isEmpty, let state = Census.Coverage.Function.State(rawValue: Swift.String(line["state"])) else { return nil }
                if state == .absent {
                    return .init(target: target, name: Swift.String(line["declaration"]), state: .absent)
                }
                return .init(
                    target: target,
                    name: Swift.String(line["function"]),
                    file: Census.Inventory.Report.path(line["file"]),
                    line: .init(Census.Inventory.Report.number(line["line"])),
                    count: Cardinal(UInt(max(0, Census.Inventory.Report.number(line["count"])))),
                    state: state
                )
            }
            self.init(
                repository: report.repository,
                head: report.head,
                platform: report.platform,
                run: report.run,
                at: report.at,
                state: state,
                lines: .init(
                    total: Cardinal(UInt(max(0, Census.Inventory.Report.number(report.package["lines"])))),
                    executed: Cardinal(UInt(max(0, Census.Inventory.Report.number(report.package["lines executed"]))))
                ),
                passed: Swift.Bool(report.package["tests passed"]) ?? false,
                functions: functions
            )
        }
    }

    extension Census.Conformances {
        public init(parsing bytes: [Swift.UInt8]) throws(Census.Inventory.Error) {
            let report = try Census.Inventory.Report(parsing: bytes)
            let state = try Census.Inventory.Report.state(of: report)
            let answers = report.lines.compactMap { line -> Census.Conformances.Answer? in
                let target = Swift.String(line["target"])
                let type = Swift.String(line["type"])
                guard !target.isEmpty, !type.isEmpty else { return nil }
                return .init(
                    target: target,
                    type: type,
                    conformance: line["conformance"].isNull ? "" : Swift.String(line["conformance"]),
                    state: Swift.String(line["state"]),
                    frozen: Swift.Bool(line["frozen"]) ?? false,
                    generic: Swift.Bool(line["generic"]) ?? false,
                    finding: line["finding"].isNull ? "" : Swift.String(line["finding"]),
                    message: line["message"].isNull ? "" : Swift.String(line["message"])
                )
            }
            self.init(
                repository: report.repository,
                head: report.head,
                platform: report.platform,
                run: report.run,
                at: report.at,
                state: state,
                types: Cardinal(UInt(max(0, Census.Inventory.Report.number(report.package["types"])))),
                answers: answers
            )
        }
    }

    extension Census.Unused {
        public init(parsing bytes: [Swift.UInt8]) throws(Census.Inventory.Error) {
            let report = try Census.Inventory.Report(parsing: bytes)
            let symbols = report.lines.compactMap { line -> Census.Unused.Symbol? in
                let module = Swift.String(line["module"])
                let name = Swift.String(line["symbol"])
                guard !module.isEmpty, !name.isEmpty else { return nil }
                return .init(
                    module: module,
                    name: name,
                    kind: Swift.String(line["kind"]),
                    word: Swift.String(line["word"]),
                    dependents: (line["dependents"].array ?? []).map { Swift.String($0) }
                )
            }
            self.init(
                repository: report.repository,
                head: report.head,
                platform: report.platform,
                run: report.run,
                at: report.at,
                dependents: (report.package["dependents"].array ?? []).map { Swift.String($0) },
                symbols: symbols
            )
        }
    }
#endif
