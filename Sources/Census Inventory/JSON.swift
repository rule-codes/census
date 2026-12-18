#if Inventory
    public import Census
    public import GitHub
    import IETF_RFC_3339
    public import JSON
    import Cardinal
    import Git
    import Path
    import Tagged
    import Text
    import Time

    extension JSON {
        public init(_ worklist: Census.Worklist) {
            self = .object([("items", .array(worklist.items.map(JSON.init)))])
        }

        public init(findings: [Census.Finding]) {
            self = .object([("findings", .array(findings.map(JSON.init)))])
        }

        public init(runs: [Census.Run]) {
            self = .object([("runs", .array(runs.map(JSON.init)))])
        }

        public init(checks: [Census.Check]) {
            self = .object([("checks", .array(checks.map(JSON.init)))])
        }

        public init(lint: [Census.Lint]) {
            self = .object([("lint", .array(lint.map(JSON.init)))])
        }

        public init(rules: Census.Lint.Rules) {
            self = .object([("totals", .array(rules.totals.map(JSON.init))), ("counts", .array(rules.counts.map(JSON.init)))])
        }

        public init(sweeps: Census.Sweeps) {
            self = .object([
                ("database", sweeps.database.map { .number(Int(clamping: $0)) } ?? JSON.null),
                ("sweeps", .array(sweeps.sweeps.map(JSON.init))),
            ])
        }

        public init(loosenings: [Census.Loosening]) {
            self = .object([("loosenings", .array(loosenings.map(JSON.init)))])
        }

        public init(harness: [Census.Harness.Result]) {
            self = .object([("harness", .array(harness.map(JSON.init)))])
        }

        public init(allocations: Census.Allocations) {
            self = .object([
                ("counts", .array(allocations.counts.map(JSON.init))),
                ("uncounted", .array(allocations.uncounted.map(JSON.init))),
                ("hops", .array(allocations.hops.map(JSON.init))),
                ("hidden", .array(allocations.hidden.map(JSON.init))),
                ("entries", .array(allocations.entries.map(JSON.init))),
            ])
        }

        public init(catalogue: Census.Catalogue) {
            self = .object([("packages", .array(catalogue.entries.map { JSON($0) }))])
        }

        public init(_ entry: Census.Catalogue.Entry, licence: Census.Catalogue.Licence? = nil) {
            self = .object(
                [
                    ("repository", .string(entry.repository.underlying)),
                    ("name", .string(entry.name)),
                    ("class", .string(entry.class.description)),
                    ("depth", .number(Int(clamping: entry.depth))),
                    ("description", entry.description.map(JSON.string) ?? .null),
                    ("products", .array(entry.products.map(JSON.string))),
                    ("takes", .array(entry.takes.map { .string($0.underlying) })),
                    ("taken", .array(entry.taken.map { .string($0.underlying) })),
                ] + (licence.map { [("licence", JSON.object([("text", .string($0.text)), ("address", .string($0.address))]))] } ?? [])
            )
        }

        public init(status: Census.Status) {
            self = .object([
                ("packages", .number(Int(clamping: status.packages))),
                ("work", .number(Int(clamping: status.work))),
                (
                    "platforms",
                    .array(
                        status.platforms.map { platform in
                            .object([
                                ("kind", .string(platform.kind.description)),
                                ("green", .number(Int(clamping: platform.green))),
                                ("red", .number(Int(clamping: platform.red))),
                                ("excepted", .number(Int(clamping: platform.excepted))),
                                ("excepted without an open issue", .number(Int(clamping: platform.unexcepted))),
                                ("empty", .number(Int(clamping: platform.empty))),
                                ("offplatform", .number(Int(clamping: platform.offplatform))),
                                ("unchecked", .number(Int(clamping: platform.unchecked))),
                            ])
                        }
                    )
                ),
                ("exceptions", .array(status.exceptions.map(JSON.init))),
            ])
        }

        public init(ready: [Census.Readiness]) {
            self = .object([("ready", .array(ready.map(JSON.init)))])
        }

        public init(traits: [Census.Traits.Derived]) {
            self = .object([
                (
                    "traits",
                    .array(
                        traits.map { derived in
                            .object([
                                ("package", .string(derived.package.underlying)),
                                ("dependency", .string(derived.dependency.identity.underlying)),
                                ("from", .string(derived.from.underlying)),
                                ("named", .array(derived.named.map(JSON.string))),
                                (
                                    "required",
                                    .array(
                                        derived.required.map { requirement in
                                            .object([
                                                ("product", .string(requirement.product)),
                                                ("target", .string(requirement.target.underlying)),
                                                ("traits", .array(requirement.traits.map(JSON.string))),
                                                ("named", .bool(requirement.isNamed)),
                                            ])
                                        }
                                    )
                                ),
                                ("unneeded", .array(derived.unneeded.map(JSON.string))),
                            ])
                        }
                    )
                )
            ])
        }

        public init(burdens: [Census.Burden]) {
            func strings(_ values: [Swift.String]) -> JSON { .array(values.map(JSON.string)) }
            self = .object([
                (
                    "burden",
                    .array(
                        burdens.map { burden in
                            .object([
                                ("package", .string(burden.package.underlying)),
                                ("resolved", .number(burden.resolved)),
                                (
                                    "dependencies",
                                    .array(
                                        burden.dependencies.map { dependency in
                                            .object([
                                                ("name", .string(dependency.name)),
                                                ("targets", strings(dependency.targets)),
                                                ("products", strings(dependency.products)),
                                                ("traits", strings(dependency.traits)),
                                            ])
                                        }
                                    )
                                ),
                                (
                                    "users",
                                    .array(
                                        burden.users.map { user in
                                            .object([
                                                ("package", .string(user.package.underlying)),
                                                ("products", strings(user.products)),
                                                ("traits", strings(user.traits)),
                                                ("built", strings(user.built)),
                                                ("unbuilt", strings(user.unbuilt)),
                                                ("resolved", strings(user.resolved)),
                                                ("kept", strings(user.kept)),
                                            ])
                                        }
                                    )
                                ),
                            ])
                        }
                    )
                )
            ])
        }

        public init(results: [Census.Result]) {
            self = .object([("results", .array(results.map(JSON.init)))])
        }

        public init(days: [Census.Result.Day]) {
            self = .object([("days", .array(days.map(JSON.init)))])
        }

        public init(_ worklist: Census.Worklist, checks: [Census.Check], lint: [Census.Lint], placement: Census.Placement? = nil) {
            var fields: [(Swift.String, JSON)] = [
                ("items", .array(worklist.items.map(JSON.init))),
                ("checks", .array(checks.map(JSON.init))),
                ("lint", .array(lint.map(JSON.init))),
            ]
            if let placement { fields.append(("placement", JSON(placement))) }
            self = .object(fields)
        }

        public init(placement: [Census.Placement]) {
            var owners: [Swift.String] = []
            for placement in placement where !owners.contains(placement.repository.owner.underlying.lowercased()) {
                owners.append(placement.repository.owner.underlying.lowercased())
            }
            self = .object([("owners", .array(owners.map(JSON.string))), ("placement", .array(placement.map(JSON.init)))])
        }

        public init(thinning: Census.Thinning) {
            self = .object([
                ("repositories", .array(thinning.repositories.map(JSON.init))),
                ("imports", .array(thinning.imports.map(JSON.init))),
            ])
        }
    }

    extension JSON {
        public init(shapes report: Census.Shape.Report) {
            self = .object([
                ("groups", .number(report.shapes.count)),
                ("unread", .array(report.unread.map { JSON.string($0.underlying) })),
                ("shapes", .array(report.shapes.map(JSON.init))),
            ])
        }

        public init(_ shape: Census.Shape) {
            self = .object([
                ("kind", .string(shape.kind.rawValue)),
                ("shape", .string(shape.text)),
                ("verdict", .string(shape.verdict?.judgement.rawValue ?? "")),
                ("job", shape.verdict?.job.map { JSON.number($0.underlying) } ?? .null),
                ("reason", .string(shape.verdict?.reason ?? "")),
                (
                    "types",
                    .array(
                        shape.types.map { bearer in
                            JSON.object([
                                ("repository", .string(bearer.repository.underlying)), ("path", .string(bearer.path.description)),
                            ])
                        }
                    )
                ),
            ])
        }

        public init(locks report: Census.Lock.Report) {
            self = .object([
                ("sources", .number(report.locks.count { !$0.isInTests })),
                ("tests", .number(report.locks.count(where: \.isInTests))),
                ("unread", .array(report.unread.map { JSON.string($0.underlying) })),
                ("locks", .array(report.locks.map(JSON.init))),
            ])
        }

        public init(_ lock: Census.Lock.Entry) {
            self = .object([
                ("repository", .string(lock.repository.underlying)),
                ("type", .string(lock.owner.description)),
                ("name", .string(lock.name)),
                ("lock", .string(lock.type)),
                ("in", .string(lock.isInTests ? "tests" : "sources")),
                ("reason", .string(lock.reason)),
                ("file", .string(lock.file.string)),
                ("line", .number(Int(clamping: lock.line.underlying))),
            ])
        }

        public init(roles: [Census.Role]) {
            self = .object([("roles", .array(roles.map(JSON.init)))])
        }

        public init(_ role: Census.Role) {
            self = .object([
                ("role", .string(role.name)),
                ("stated", role.stated.map(JSON.string) ?? .null),
                ("holder", .string(role.holder.underlying)),
                ("class", .string(role.class.rawValue)),
                ("description", role.description.map(JSON.string) ?? .null),
                (
                    "others",
                    .array(
                        role.others.map { other in
                            JSON.object([
                                ("repository", .string(other.repository.underlying)), ("path", .string(other.path.description)),
                                ("kind", .string(other.kind.rawValue)),
                            ])
                        }
                    )
                ),
            ])
        }

        public init(settled: [Census.Settled]) {
            self = .object([("settled", .array(settled.map(JSON.init)))])
        }

        public init(_ settled: Census.Settled) {
            self.init([
                ("repository", .text(settled.repository.underlying)),
                ("path", .text(settled.path.description)),
                ("kind", .init(word: settled.kind)),
                ("layout", .text(settled.layout)),
                ("heads", .number(Int(clamping: settled.heads))),
            ])
        }

        public init(namesakes: [Census.Namesake]) {
            self = .object([("namesakes", .array(namesakes.map(JSON.init)))])
        }

        public init(_ namesake: Census.Namesake) {
            self.init([
                ("atom", .text(namesake.atom.underlying)),
                ("repository", .text(namesake.repository.underlying)),
                ("path", .text(namesake.path.description)),
                ("sameShape", .flag(namesake.sharesShape)),
                ("kind", .init(word: namesake.kind)),
                ("verdict", .text(namesake.verdict?.judgement.rawValue ?? "")),
                ("job", namesake.verdict?.job.map { .number($0.underlying) } ?? .absent),
                ("reason", .text(namesake.verdict?.reason ?? "")),
            ])
        }
    }

    extension JSON {
        public init(_ finding: Census.Finding) {
            self.init([
                ("rule", .init(word: finding.rule)),
                ("package", .text(finding.package.underlying)),
                ("detail", .text(finding.detail)),
            ])
        }

        public init(_ repository: Census.Thinning.Repository) {
            self.init([
                ("repository", .text(repository.repository.underlying)),
                ("class", .init(word: repository.class)),
                ("rootLines", .number(Int(clamping: repository.root.lines))),
                ("leafLines", .number(Int(clamping: repository.leaf.lines))),
                ("rootTargets", .number(Int(clamping: repository.root.targets))),
                ("leafTargets", .number(Int(clamping: repository.leaf.targets))),
                ("signal", .text(repository.signal)),
            ])
        }

        public init(_ repeated: Census.Thinning.Import.Repeated) {
            self.init([
                ("module", .text(repeated.module)),
                ("kind", .init(word: repeated.kind)),
                ("depth", repeated.depth.map { .number(Int(clamping: $0)) } ?? .absent),
                ("repositories", .list(repeated.repositories.map(\.underlying))),
                ("targets", .number(Int(clamping: repeated.targets))),
                ("files", .number(Int(clamping: repeated.files))),
            ])
        }

        public init(_ item: Census.Worklist.Item) {
            let source: (Swift.String, Census.Inventory.Field) =
                switch item.source {
                case .rule(let rule): ("rule", .init(word: rule))
                case .signal(let signal): ("signal", .init(word: signal))
                }
            self.init([
                source,
                ("package", .text(item.package.underlying)),
                ("action", .text(item.action)),
                ("detail", .text(item.detail)),
            ])
        }

        public init(_ kind: Census.Kind) {
            var fields: [(Swift.String, Census.Inventory.Field)] = [
                ("package", .text(kind.package.underlying)),
                ("parent", .text(kind.parent.underlying)),
                ("standing", .init(word: kind.standing)),
            ]
            if let round = kind.round { fields.append(("round", .number(Int(clamping: round)))) }
            self.init(fields)
        }

        public init(_ placement: Census.Placement) {
            let statement = placement.statement
            var fields: [(Swift.String, Census.Inventory.Field)] = [
                ("repository", .text(placement.repository.description)),
                ("owner", .text(placement.repository.owner.underlying)),
                ("visibility", .init(word: placement.visibility)),
                ("archived", .flag(placement.archived)),
                ("class", statement.class.map { .init(word: $0) } ?? .absent),
            ]
            if let description = placement.description { fields.append(("description", .text(description))) }
            if let readme = statement.readme { fields.append(("readme", .text(readme))) }
            if !statement.platforms.isEmpty { fields.append(("platforms", .list(statement.platforms))) }
            if let target = statement.embeddedTarget { fields.append(("embedded-target", .text(target))) }
            if let upstream = statement.upstream { fields.append(("upstream", .text(upstream))) }
            if let matches = statement.matches { fields.append(("matches", .text(matches))) }
            if let ci = statement.ci { fields.append(("ci", .text(ci))) }
            if let role = statement.role { fields.append(("role", .text(role))) }
            if let latest = statement.latest { fields.append(("latest", .text(latest))) }
            if let organization = statement.organization { fields.append(("organization", .text(organization))) }
            if let layer = statement.layer {
                fields.append(("platform", .flag(true)))
                fields.append(("layer", .init(word: layer)))
            }
            if let proof = statement.proof {
                fields.append(("upstream-tests", .number(Int(clamping: proof.tests))))
                fields.append(("upstream-passing", .number(Int(clamping: proof.passing))))
            }
            if let differences = statement.differences { fields.append(("differences", .list(differences))) }
            if let tagged = statement.tagged { fields.append(("tagged", .list(tagged))) }
            if let depth = placement.depth { fields.append(("depth", .number(Int(clamping: depth)))) }
            var members = fields.map { column, field in (column, field.json) }
            if !statement.exceptions.isEmpty { members.append(("exceptions", .array(statement.exceptions.map(JSON.init)))) }
            self = .object(members)
        }

        public init(_ exception: Census.Exception) {
            self = .object([
                ("kind", .string(exception.kind.rawValue)),
                ("issue", .string(exception.issue.description)),
                ("who", .string(exception.who)),
                ("at", exception.at.map { .number(Int(clamping: $0.seconds)) } ?? .null),
            ])
        }

        public init(_ held: Census.Exception.Held) {
            self = .object([
                ("repository", .string(held.repository.underlying)),
                ("kind", .string(held.exception.kind.rawValue)),
                ("issue", .string(held.exception.issue.description)),
                ("issue state", held.state.map { .string("\($0)") } ?? .null),
                ("who", .string(held.exception.who)),
                ("at", held.exception.at.map { .number(Int(clamping: $0.seconds)) } ?? .null),
            ])
        }

        public init(_ listing: Census.Placement.Listing) {
            self = .object([
                ("owners", .array(listing.owners.map { .string($0.underlying) })),
                ("at", .number(Int(clamping: listing.at.seconds))),
                ("complete", .bool(listing.complete)),
                ("gone", .array(listing.gone.map { .string($0.underlying) })),
                ("placements", .array(listing.placements.map(JSON.init))),
            ])
        }

        public init(_ run: Census.Run) {
            self.init([
                ("run", .number(run.id.underlying)),
                ("name", .text(run.name)),
                ("at", .number(Int(clamping: run.at.seconds))),
            ])
        }

        public init(_ check: Census.Check) {
            self.init([
                ("repository", .text(check.repository.underlying)),
                ("head", .text(check.head.rawValue)),
                ("kind", .init(word: check.kind)),
                ("state", .init(word: check.state)),
                ("since", .number(Int(clamping: check.since.seconds))),
                ("detail", .text(check.detail)),
                ("run", .text(check.run)),
                ("at", .number(Int(clamping: check.at.seconds))),
            ])
        }

        public init(_ lint: Census.Lint) {
            self.init([
                ("repository", .text(lint.repository.underlying)),
                ("head", .text(lint.head.rawValue)),
                ("tool", .init(word: lint.tool)),
                ("measured", .flag(lint.measured)),
                ("findings", lint.measured ? .number(Int(clamping: lint.findings)) : .absent),
                ("notes", .number(Int(clamping: lint.notes))),
                ("run", .text(lint.run)),
                ("at", .number(Int(clamping: lint.at.seconds))),
            ])
        }

        public init(_ coverage: Census.Coverage) {
            self = .object([
                ("repository", .string(coverage.repository.underlying)),
                ("sha", .string(coverage.head.rawValue)),
                ("platform", .string(coverage.platform)),
                ("run", .string(coverage.run)),
                ("at", .number(Int(clamping: coverage.at.seconds))),
                ("state", .string(coverage.state.rawValue)),
                ("functions", .number(coverage.executed + coverage.never)),
                ("executed", .number(coverage.executed)),
                ("never executed", .number(coverage.never)),
                ("absent", .number(coverage.absent)),
                ("lines", .number(Int(clamping: coverage.lines.total))),
                ("lines executed", .number(Int(clamping: coverage.lines.executed))),
                ("tests passed", .bool(coverage.passed)),
                (
                    "targets",
                    .array(
                        coverage.targets.map { target in
                            JSON.object([
                                ("target", .string(target)),
                                (
                                    "functions",
                                    .array(
                                        coverage.functions.filter { $0.target == target }.map { function in
                                            JSON.object([
                                                ("function", .string(function.name)),
                                                ("file", .string(function.file)),
                                                ("line", .number(function.line.underlying)),
                                                ("count", .number(Int(clamping: function.count))),
                                                ("state", .string(function.state.rawValue)),
                                            ])
                                        }
                                    )
                                ),
                            ])
                        }
                    )
                ),
            ])
        }

        public init(_ conformances: Census.Conformances) {
            self = .object([
                ("repository", .string(conformances.repository.underlying)),
                ("sha", .string(conformances.head.rawValue)),
                ("platform", .string(conformances.platform)),
                ("run", .string(conformances.run)),
                ("at", .number(Int(clamping: conformances.at.seconds))),
                ("state", .string(conformances.state.rawValue)),
                ("types", .number(Int(clamping: conformances.types))),
                ("possible and missing", .number(Int(clamping: conformances.count("possible and missing")))),
                ("declared and inferred", .number(Int(clamping: conformances.count("declared and inferred")))),
                ("unknown", .number(conformances.unknown)),
                ("absent", .number(conformances.absent)),
                (
                    "answers",
                    .array(
                        conformances.answers.map { answer in
                            JSON.object([
                                ("target", .string(answer.target)),
                                ("type", .string(answer.type)),
                                ("conformance", .string(answer.conformance)),
                                ("state", .string(answer.state)),
                                ("frozen", .bool(answer.frozen)),
                                ("generic", .bool(answer.generic)),
                                ("finding", .string(answer.finding)),
                                ("message", .string(answer.message)),
                            ])
                        }
                    )
                ),
            ])
        }

        public init(_ unused: Census.Unused) {
            self = .object([
                ("repository", .string(unused.repository.underlying)),
                ("sha", .string(unused.head.rawValue)),
                ("platform", .string(unused.platform)),
                ("run", .string(unused.run)),
                ("at", .number(Int(clamping: unused.at.seconds))),
                ("dependents", .array(unused.dependents.map(JSON.string))),
                ("symbols", .number(unused.symbols.count)),
                ("unused symbols", .number(unused.unused.count)),
                ("names", .number(unused.names.all.count)),
                ("unused names", .number(unused.names.unused.count)),
                (
                    "entries",
                    .array(
                        unused.symbols.map { symbol in
                            JSON.object([
                                ("module", .string(symbol.module)),
                                ("symbol", .string(symbol.name)),
                                ("kind", .string(symbol.kind)),
                                ("word", .string(symbol.word)),
                                ("state", .string(symbol.dependents.isEmpty ? "unused" : "used")),
                                ("dependents", .array(symbol.dependents.map(JSON.string))),
                            ])
                        }
                    )
                ),
            ])
        }

        public init(_ interface: Census.Interface) {
            self = .object([
                ("repository", .string(interface.repository.underlying)),
                ("sha", .string(interface.head.rawValue)),
                ("platform", .string(interface.platform)),
                ("run", .string(interface.run)),
                ("at", .number(Int(clamping: interface.at.seconds))),
                (
                    "modules",
                    .array(
                        interface.modules.map { module in
                            JSON.object([
                                ("module", .string(module)),
                                (
                                    "symbols",
                                    .array(
                                        interface.symbols.filter { $0.module == module }.map { symbol in
                                            JSON.object([
                                                ("kind", .string(symbol.kind)),
                                                ("name", .string(symbol.name)),
                                                ("declaration", .string(symbol.declaration)),
                                                ("conformances", .array(symbol.conformances.map(JSON.string))),
                                            ])
                                        }
                                    )
                                ),
                            ])
                        }
                    )
                ),
                ("text", .string(interface.text)),
            ])
        }

        public init(_ result: Census.Harness.Result) {
            self.init([
                ("repository", .text(result.repository.underlying)),
                ("head", .text(result.head.rawValue)),
                ("tool", .text(result.tool)),
                ("verdict", .text(result.verdict)),
                ("reason", .text(result.reason)),
                ("before", .number(Int(clamping: result.before))),
                ("after", .number(Int(clamping: result.after))),
                ("run", .text(result.run)),
                ("at", .number(Int(clamping: result.at.seconds))),
            ])
        }

        public init(_ count: Census.Allocation.Count) {
            self.init([
                ("repository", .text(count.repository.underlying)),
                ("head", .text(count.head.rawValue)),
                ("target", .text(count.target)),
                ("call", .text(count.call)),
                ("count", .number(Int(clamping: count.count))),
                ("expected", .number(Int(clamping: count.expected))),
                ("state", .text(count.held ? "held" : "over")),
                ("run", .text(count.run)),
                ("at", .number(Int(clamping: count.at.seconds))),
            ])
        }

        public init(_ count: Census.Hop.Count) {
            self.init([
                ("repository", .text(count.repository.underlying)),
                ("head", .text(count.head.rawValue)),
                ("functions", .number(Int(clamping: count.functions))),
                ("switches", .number(Int(clamping: count.switches))),
                ("spawns", .number(Int(clamping: count.spawns))),
                ("unknown", .number(Int(clamping: count.unknown))),
                ("neither", .number(Int(clamping: count.neither))),
                ("run", .text(count.run)),
                ("at", .number(Int(clamping: count.at.seconds))),
            ])
        }

        public init(_ count: Census.Hidden.Count) {
            var columns: [(Swift.String, Census.Inventory.Field)] = [
                ("repository", .text(count.repository.underlying)),
                ("head", .text(count.head.rawValue)),
                ("functions", .number(Int(clamping: count.functions))),
                ("hidden", .number(Int(clamping: count.hidden))),
                ("unknown", .number(Int(clamping: count.unknown))),
                ("clean", .number(Int(clamping: count.clean))),
            ]
            for (name, value) in zip(Census.Hidden.Sources.names, [Cardinal](count.sources)) { columns.append((name, .number(Int(clamping: value)))) }
            columns.append(("run", .text(count.run)))
            columns.append(("at", .number(Int(clamping: count.at.seconds))))
            self.init(columns)
        }

        public init(_ entry: Census.Hidden.Entry) {
            self.init([
                ("repository", .text(entry.repository.underlying)),
                ("head", .text(entry.head.rawValue)),
                ("function", .text(entry.function)),
                ("sources", .list(entry.sources)),
                ("lines", .list(entry.lines)),
                ("run", .text(entry.run)),
                ("at", .number(Int(clamping: entry.at.seconds))),
            ])
        }

        public init(_ loosening: Census.Loosening) {
            self.init([
                ("repository", .text(loosening.repository.underlying)),
                ("commit", .text(loosening.commit.rawValue)),
                ("file", .text(loosening.file)),
                ("line", .number(Int(clamping: loosening.line))),
                ("kind", .text(loosening.kind)),
                ("test", .text(loosening.test)),
                ("named", .flag(loosening.named)),
                ("run", .text(loosening.run)),
                ("at", .number(Int(clamping: loosening.at.seconds))),
            ])
        }

        public init(_ uncounted: Census.Allocation.Uncounted) {
            self.init([
                ("repository", .text(uncounted.repository.underlying)),
                ("head", .text(uncounted.head.rawValue)),
                ("target", .text(uncounted.target)),
                ("declaration", .text(uncounted.declaration)),
                ("reason", .text(uncounted.reason)),
                ("run", .text(uncounted.run)),
                ("at", .number(Int(clamping: uncounted.at.seconds))),
            ])
        }

        public init(_ readiness: Census.Readiness) {
            self = .object([
                ("repository", .string(readiness.repository.underlying)),
                ("head", readiness.head.map(\.rawValue).map(JSON.string) ?? .null),
                ("ready", .bool(readiness.isReady)),
                ("missing", .array(readiness.missing.map(JSON.string))),
                ("exceptions", .array(readiness.exceptions.map(JSON.init))),
            ])
        }

        public init(_ count: Census.Lint.Count) {
            self.init([
                ("repository", .text(count.repository.underlying)),
                ("head", .text(count.head.rawValue)),
                ("tool", .init(word: count.tool)),
                ("rule", .text(count.rule)),
                ("severity", .init(word: count.severity)),
                ("findings", .number(Int(clamping: count.findings))),
                ("run", .text(count.run)),
                ("at", .number(Int(clamping: count.at.seconds))),
            ])
        }

        public init(_ total: Census.Lint.Total) {
            self.init([
                ("tool", .init(word: total.tool)),
                ("rule", .text(total.rule)),
                ("severity", .init(word: total.severity)),
                ("findings", .number(Int(clamping: total.findings))),
                ("repositories", .number(Int(clamping: total.repositories))),
            ])
        }

        public init(_ sweep: Census.Sweep.Held) {
            let fields: [(Swift.String, Census.Inventory.Field)] = [
                ("sweep", .number(sweep.id.underlying)),
                ("kind", .init(word: sweep.kind)),
                ("run", .text(sweep.run)),
                ("started", sweep.started.map { .number(Int(clamping: $0.seconds)) } ?? .absent),
                ("at", .number(Int(clamping: sweep.at.seconds))),
                ("partial", .flag(sweep.partial)),
                ("rule", .text(sweep.rule)),
                ("swift", .text(sweep.swift)),
                ("image", .text(sweep.image)),
                ("results", .number(Int(clamping: sweep.results))),
                ("green", .number(Int(clamping: sweep.green))),
                ("red", .number(Int(clamping: sweep.red))),
                ("runnerSeconds", sweep.ran.map { .number(Int(clamping: $0)) } ?? .absent),
                ("waitSeconds", sweep.waited.map { .number(Int(clamping: $0)) } ?? .absent),
            ]
            var object = fields.map { column, field in (column, field.json) }
            if !sweep.jobs.isEmpty || !sweep.totals.isEmpty {
                object.append(("jobs", .array(sweep.jobs.map(JSON.init))))
                object.append(("totals", .array(sweep.totals.map(JSON.init))))
            }
            self = .object(object)
        }

        public init(_ job: Census.Sweep.Job) {
            func number(_ value: Cardinal?) -> Census.Inventory.Field { value.map { .number(Int(clamping: $0)) } ?? .absent }
            func time(_ value: Time.Instant?) -> Census.Inventory.Field { value.map { .number(Int(clamping: $0.seconds)) } ?? .absent }
            self.init([
                ("name", .text(job.name)),
                ("part", job.part.map { .text($0) } ?? .absent),
                ("tested", number(job.tested)),
                ("members", number(job.members)),
                ("files", number(job.files)),
                ("buildSeconds", number(job.build)),
                ("testSeconds", number(job.test)),
                ("rounds", number(job.rounds)),
                ("seconds", number(job.seconds)),
                ("queued", time(job.queued)),
                ("started", time(job.started)),
                ("completed", time(job.completed)),
                ("waitSeconds", job.waited.map { .number(Int(clamping: $0)) } ?? .absent),
                ("conclusion", .text(job.conclusion)),
            ])
        }

        public init(_ result: Census.Result) {
            func number(_ value: Cardinal?) -> Census.Inventory.Field { value.map { .number(Int(clamping: $0)) } ?? .absent }
            self.init([
                ("repository", .text(result.repository.underlying)),
                ("head", .text(result.head.rawValue)),
                ("kind", .init(word: result.kind)),
                ("state", .init(word: result.state)),
                ("reason", result.reason.map { .init(word: $0) } ?? .absent),
                ("detail", .text(result.detail)),
                ("tests", number(result.tests)),
                ("testSeconds", number(result.testSeconds)),
                ("seconds", number(result.seconds)),
                ("run", .text(result.run)),
                ("at", .number(Int(clamping: result.at.seconds))),
            ])
        }

        public init(_ day: Census.Result.Day) {
            func number(_ value: Cardinal?) -> Census.Inventory.Field { value.map { .number(Int(clamping: $0)) } ?? .absent }
            self.init([
                ("repository", .text(day.repository.underlying)),
                ("kind", .init(word: day.kind)),
                ("day", .text(Census.Result.Day.date(day.day))),
                ("sweeps", .number(Int(clamping: day.sweeps))),
                ("green", .number(Int(clamping: day.green))),
                ("red", .number(Int(clamping: day.red))),
                ("medianTestSeconds", number(day.median)),
                ("longestTestSeconds", number(day.longest)),
            ])
        }

        public init(_ ingestion: Census.Run.Ingestion) {
            self.init([
                ("run", .number(ingestion.run.underlying)),
                ("stored", .number(Int(clamping: ingestion.stored))),
                ("known", .number(Int(clamping: ingestion.known))),
            ])
        }

        public init(_ tally: Census.Tally) {
            self.init([
                ("repositoryRevisions", .number(Int(clamping: tally.revisions))),
                ("packages", .number(Int(clamping: tally.packages))),
                ("packageDependencies", .number(Int(clamping: tally.dependencies))),
                ("products", .number(Int(clamping: tally.products))),
                ("targets", .number(Int(clamping: tally.targets))),
                ("declarations", .number(Int(clamping: tally.declarations))),
                ("packageTraits", .number(Int(clamping: tally.traits))),
                ("targetDependencies", .number(Int(clamping: tally.requirements))),
                ("imports", .number(Int(clamping: tally.imports))),
                ("failures", .number(Int(clamping: tally.failures))),
            ])
        }
    }

    extension JSON {
        public init(record work: Census.Sweep.Work) {
            let outcomes = work.outcomes
            let jobs = work.jobs.map(JSON.init(job:))
            let parts: [JSON] = (work.plan["parts"].array ?? []).map { part in
                let id = Swift.String(part["id"])
                var row: [(Swift.String, JSON)] = [
                    ("id", part["id"]),
                    ("tested", .number(part["tested"].array?.count ?? 0)),
                    ("members", .number(part["members"].array?.count ?? 0)),
                    ("files", part["files"]),
                ]
                if let timing = work.timings.first(where: { Swift.String($0["part"]) == id }) {
                    row = Self.merged(row, timing.object?.map { ($0.key, $0.value) } ?? [])
                }
                let job = jobs.first { Swift.String($0["part"]) == id }
                row = Self.merged(row, ["queued", "started", "completed", "conclusion"].map { ($0, job?[$0] ?? .null) })
                return .object(row.filter { $0.0 != "part" })
            }
            var counts: [Swift.String: Swift.Int] = [:]
            for outcome in outcomes { counts[Swift.String(outcome["state"]), default: 0] += 1 }
            func first(_ key: Swift.String) -> Swift.String {
                work.toolchains.lazy.map { Swift.String($0[key]) }.first { !$0.isEmpty } ?? ""
            }
            self = .object([
                ("platform", .string(work.platform)),
                ("run", .string(work.run)),
                ("started", .string(work.started)),
                ("finished", .string(work.finished)),
                ("partial", .bool(work.partial)),
                ("scope", .string(work.scope)),
                ("tested", .array(work.tested.map(JSON.string))),
                ("rule", .string(work.rule)),
                ("swift", .string(first("swift"))),
                ("image", .string(first("image"))),
                ("jobs", .array(jobs)),
                ("counts", .object(counts.keys.sorted().map { ($0, .number(counts[$0] ?? 0)) })),
                ("heads", .object(work.heads.map { ("\(Swift.String($0["owner"]))/\(Swift.String($0["name"]))", $0["sha"]) })),
                ("parts", .array(parts)),
                ("results", .array(outcomes)),
                ("lint", .init(lint: work.lint)),
                ("allocations", .array(work.allocations.sorted { Swift.String($0["name"]) < Swift.String($1["name"]) })),
                ("validate", .array(work.validate.sorted { Swift.String($0["name"]) < Swift.String($1["name"]) })),
                ("hops", .array(work.hops.sorted { Swift.String($0["name"]) < Swift.String($1["name"]) })),
                ("hidden", .array(work.hidden.sorted { Swift.String($0["name"]) < Swift.String($1["name"]) })),
                ("readme", .array(work.readme.sorted { Swift.String($0["name"]) < Swift.String($1["name"]) })),
                ("interface", .array(work.interface.sorted { Swift.String($0["name"]) < Swift.String($1["name"]) })),
                ("coverage", .array(work.coverage.sorted { Swift.String($0["name"]) < Swift.String($1["name"]) })),
                ("conformances", .array(work.conformances.sorted { Swift.String($0["name"]) < Swift.String($1["name"]) })),
                ("settings", .array(work.settings.sorted { Swift.String($0["name"]) < Swift.String($1["name"]) })),
                (
                    "expectations",
                    .array(
                        work.expectations.sorted {
                            [Swift.String($0["name"]), Swift.String($0["commit"]), Swift.String($0["file"]), Swift.String($0["line"])]
                                .lexicographicallyPrecedes([Swift.String($1["name"]), Swift.String($1["commit"]), Swift.String($1["file"]), Swift.String($1["line"])])
                        }
                    )
                ),
            ])
        }

        public init(job: GitHub.Workflow.Run.Job) {
            self = .object([
                ("name", .string(job.name)),
                ("queued", job.queued.map { .string($0.description) } ?? .null),
                ("started", job.started.map { .string($0.description) } ?? .null),
                ("completed", job.completed.map { .string($0.description) } ?? .null),
                ("conclusion", job.conclusion.map { .string(Self.word(of: $0)) } ?? .null),
                ("runner", job.runner.map(JSON.string) ?? .null),
                ("part", Self.part(of: job.name).map(JSON.string) ?? .null),
            ])
        }

        static func word(of conclusion: GitHub.Workflow.Run.Job.Conclusion) -> Swift.String {
            switch conclusion {
            case .success: "success"
            case .failure: "failure"
            case .cancelled: "cancelled"
            case .skipped: "skipped"
            case .neutral: "neutral"
            case .timedOut: "timed_out"
            case .actionRequired: "action_required"
            }
        }

        public init(lint results: [JSON]) {
            var findings = 0
            for result in results {
                for (_, count) in result["findings"].object ?? [] { findings += Swift.Int(count) ?? 0 }
            }
            self = .object([
                ("repositories", .number(results.count)),
                ("measured", .number(results.count { Swift.Bool($0["measured"]) == true })),
                ("findings", .number(findings)),
                ("package_failed", .number(results.count { Swift.Int($0["package_status"]) != 0 })),
                ("results", .array(results.sorted { Swift.String($0["name"]) < Swift.String($1["name"]) })),
            ])
        }

        // swift-linter:disable:next raw concept
        // REASON: a path inside the platform's branch, written with / on every platform, not a path on this machine.
        public init(state: JSON, after work: Census.Sweep.Work, record file: Swift.String) {
            guard !work.probe else {
                self = state
                return
            }
            var members = state.object?.map { ($0.key, $0.value) } ?? [("heads", .object([])), ("green", .object([]))]
            if !work.partial {
                members = Self.merged(
                    members,
                    [
                        ("heads", .object(work.heads.map { (Swift.String($0["name"]), $0["sha"]) })),
                        ("started", .string(work.started)),
                    ]
                )
            }
            members = Self.merged(members, [("record", .string(file))])
            let green: [(Swift.String, JSON)] = work.outcomes
                .filter { Swift.String($0["state"]) == "green" }
                .map { (Swift.String($0["name"]), .object([("sha", $0["sha"]), ("run", .string(work.run))])) }
            members = Self.merged(members, [("green", .object(Self.merged(Self.members(members, "green"), green)))])
            if !work.lint.isEmpty {
                let linted: [(Swift.String, JSON)] = work.lint.map {
                    (Swift.String($0["name"]), .string("\(Swift.String($0["sha"])) \(work.rule)"))
                }
                members = Self.merged(members, [("lint", .object(Self.merged(Self.members(members, "lint"), linted)))])
            }
            let counted: [(Swift.String, JSON)] = work.hops
                .filter { Swift.String($0["state"]) == "green" && !Swift.String($0["key"]).isEmpty }
                .map { (Swift.String($0["name"]), $0["key"]) }
            if !counted.isEmpty {
                members = Self.merged(members, [("hops", .object(Self.merged(Self.members(members, "hops"), counted)))])
            }
            let read: [(Swift.String, JSON)] = work.hidden
                .filter { Swift.String($0["state"]) == "green" && !Swift.String($0["key"]).isEmpty }
                .map { (Swift.String($0["name"]), $0["key"]) }
            if !read.isEmpty {
                members = Self.merged(members, [("hidden", .object(Self.merged(Self.members(members, "hidden"), read)))])
            }
            self = .object(members)
        }

        static func merged(_ object: [(Swift.String, JSON)], _ members: [(Swift.String, JSON)]) -> [(Swift.String, JSON)] {
            var result = object
            for (key, value) in members {
                if let index = result.firstIndex(where: { $0.0 == key }) {
                    result[index].1 = value
                } else {
                    result.append((key, value))
                }
            }
            return result
        }

        static func members(_ members: [(Swift.String, JSON)], _ key: Swift.String) -> [(Swift.String, JSON)] {
            members.first { $0.0 == key }?.1.object?.map { ($0.key, $0.value) } ?? []
        }

        static func part(of name: Swift.String) -> Swift.String? {
            guard name.hasSuffix(")"), let open = name.lastIndex(of: "(") else { return nil }
            let part = name[name.index(after: open)..<name.index(before: name.endIndex)]
            guard !part.isEmpty, !part.contains(","), !part.contains("("), !part.contains(")") else { return nil }
            return Swift.String(part)
        }
    }

    extension JSON {
        public init(plans: [Census.Sweep.Plan]) {
            self = .object([("plans", .array(plans.map(JSON.init)))])
        }

        public init(_ plan: Census.Sweep.Plan) {
            self = .object([
                ("kind", .string(plan.kind.description)),
                ("run", .string(plan.run)),
                ("started", .number(Swift.Int(clamping: plan.started.seconds))),
                (
                    "parts",
                    .array(
                        plan.parts.map { part in
                            .object([("id", .string(part.id)), ("tests", .array(part.repositories.map { .string($0.underlying) }))])
                        }
                    )
                ),
            ])
        }
    }
#endif
