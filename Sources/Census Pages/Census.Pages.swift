#if ISO_9075
    public import Cardinal
    public import Census
    import Census_Rules
    import Census_Store
    public import GitHub
    public import ISO_9075_Call_Level_Interface
    import Tagged
    public import Time

    extension Census.Pages {
        public init<Database: ISO.`9075`.Database>(
            _ database: Database,
            showing visibilities: Swift.Set<GitHub.Repository.Visibility> = [.public],
            measuring size: (@Sendable () async -> Cardinal?)? = nil,
            now: (@Sendable () -> Time.Instant)? = nil,
            keeping age: Swift.Duration = .seconds(60)
        ) {
            let roles = Held<[Census.Role]>(for: age) { () async throws(Census.Absence) -> [Census.Role] in
                try await Self.roles(on: database, in: nil)
            }
            self.init(
                worklist: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    let (findings, depths) = try await Self.worklist(on: database, in: input.run, hiding: hidden)
                    let shown =
                        input.repository.map { repository in
                            findings.filter { Census.Package.lies($0.package, in: repository) }
                        } ?? findings
                    let signals = input.run == nil ? try await Self.signals(on: database, of: input.repository, hiding: hidden) : []
                    if let repository = input.repository, shown.isEmpty, signals.isEmpty,
                        try await !Self.holds(repository, on: database, in: input.run),
                        try await Self.placements(on: database, owner: nil, repository: repository, hiding: hidden, showing: visibilities).isEmpty
                    {
                        throw .notFound
                    }
                    return Census.Worklist(shown, signals: signals, depths: depths)
                },
                findings: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    return try await Self.findings(on: database, of: input.rule.map { [$0] } ?? Census.Rule.allCases, in: input.run, hiding: hidden)
                },
                runs: { _ throws(Census.Absence) in
                    try await Self.runs(on: database)
                },
                checks: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    let shown = try await Self.shown(on: database, hiding: hidden)
                    do throws(ISO.`9075`.Error) {
                        return try await Census.Store(database)
                            .checks(repository: input.repository, kind: input.kind, state: input.state)
                            .filter { shown.contains($0.repository.underlying.lowercased()) }
                    } catch {
                        throw .unreadable
                    }
                },
                lint: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    let shown = try await Self.shown(on: database, hiding: hidden)
                    do throws(ISO.`9075`.Error) {
                        return try await Census.Store(database)
                            .lint(repository: input.repository, tool: input.tool)
                            .filter { shown.contains($0.repository.underlying.lowercased()) }
                    } catch {
                        throw .unreadable
                    }
                },
                rules: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    let shown = try await Self.shown(on: database, hiding: hidden)
                    let counts: [Census.Lint.Count]
                    do throws(ISO.`9075`.Error) {
                        counts = try await Census.Store(database)
                            .counts(repository: input.repository, tool: input.tool, rule: input.rule)
                            .filter { shown.contains($0.repository.underlying.lowercased()) }
                    } catch {
                        throw .unreadable
                    }
                    let asked = input.repository != nil || input.rule != nil
                    return Census.Lint.Rules(totals: Census.Lint.Total.of(counts), counts: asked ? counts : [])
                },
                sweeps: { input throws(Census.Absence) in
                    let disclosed = try await Self.disclosed(on: database, showing: visibilities)
                    let sweeps: [Census.Sweep.Held]
                    do throws(ISO.`9075`.Error) {
                        sweeps = try await Census.Store(database).sweeps(kind: input.kind, sweep: input.sweep, limit: input.limit ?? 60)
                            .filter { Self.discloses(disclosed, run: $0.run) }
                    } catch {
                        throw .unreadable
                    }
                    if input.sweep != nil, sweeps.isEmpty { throw .notFound }
                    return Census.Sweeps(database: await size?(), sweeps: sweeps)
                },
                plans: { _ throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    guard let now else { throw .notFound }
                    let shown = try await Self.shown(on: database, hiding: hidden)
                    let disclosed = try await Self.disclosed(on: database, showing: visibilities)
                    do throws(ISO.`9075`.Error) {
                        return try await Census.Sweep.Plan.running(since: Time.Instant(secondsSinceUnixEpoch: now().seconds - 8 * 3_600), in: database)
                            .filter { Self.discloses(disclosed, run: $0.run) }
                            .map { Census.Sweep.Plan($0, showing: { shown.contains($0.underlying.lowercased()) }) }
                    } catch {
                        throw .unreadable
                    }
                },
                harness: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    do throws(ISO.`9075`.Error) {
                        return try await Census.Store(database)
                            .harness(repository: input.repository, tool: input.tool)
                            .filter { !Self.hides(hidden, $0.repository) }
                    } catch {
                        throw .unreadable
                    }
                },
                loosenings: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    do throws(ISO.`9075`.Error) {
                        return try await Census.Store(database)
                            .loosenings(repository: input.repository, limit: Census.Loosening.listed)
                            .filter { !Self.hides(hidden, $0.repository) }
                    } catch {
                        throw .unreadable
                    }
                },
                traits: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if Self.hides(hidden, input.repository) { throw .notFound }
                    if let run = input.run, try await !Self.runs(on: database).contains(where: { $0.id == run }) { throw .notFound }
                    guard try await Self.holds(input.repository, on: database, in: input.run) else { throw .notFound }
                    do throws(ISO.`9075`.Error) {
                        return try await Census.Rules(database).traits(in: input.run)
                            .filter { Census.Package.lies($0.package, in: input.repository) }
                    } catch {
                        throw .unreadable
                    }
                },
                burden: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    if let run = input.run, try await !Self.runs(on: database).contains(where: { $0.id == run }) { throw .notFound }
                    if let repository = input.repository, try await !Self.holds(repository, on: database, in: input.run) { throw .notFound }
                    let burdens: [Census.Burden]
                    do throws(ISO.`9075`.Error) {
                        burdens = try await Census.Rules(database).burdens(in: input.run)
                    } catch {
                        throw .unreadable
                    }
                    return burdens.compactMap { burden in
                        if let repository = input.repository {
                            guard Census.Package.lies(burden.package, in: repository) else { return nil }
                        } else if burden.resolved == 0, burden.users.allSatisfy(\.kept.isEmpty) {
                            return nil
                        }
                        return Self.hiding(hidden, in: burden)
                    }
                },
                counts: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    let shown = try await Self.shown(on: database, hiding: hidden)
                    do throws(ISO.`9075`.Error) {
                        let held = try await Census.Store(database).allocations(repository: input.repository)
                        return Census.Allocations(
                            counts: held.counts.filter { shown.contains($0.repository.underlying.lowercased()) },
                            uncounted: held.uncounted.filter { shown.contains($0.repository.underlying.lowercased()) }
                        )
                    } catch {
                        throw .unreadable
                    }
                },
                ready: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    let repositories: [Census.Repository.ID]
                    do throws(ISO.`9075`.Error) {
                        repositories = try await Census.Store(database).repositories(in: nil)
                    } catch {
                        throw .unreadable
                    }
                    let asked =
                        repositories
                        .filter { !Self.hides(hidden, $0) }
                        .filter { repository in
                            input.repository.map { $0.underlying.lowercased() == repository.underlying.lowercased() } ?? true
                        }
                        .sorted { $0.underlying.lowercased().utf8.lexicographicallyPrecedes($1.underlying.lowercased().utf8) }
                    if input.repository != nil, asked.isEmpty { throw .notFound }
                    do throws(ISO.`9075`.Error) {
                        return try await Census.Store(database).readiness(of: asked)
                    } catch {
                        throw .unreadable
                    }
                },
                results: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if Self.hides(hidden, input.repository) { throw .notFound }
                    do throws(ISO.`9075`.Error) {
                        return try await Census.Store(database).results(repository: input.repository, kind: input.kind, limit: input.limit)
                    } catch {
                        throw .unreadable
                    }
                },
                days: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if Self.hides(hidden, input.repository) { throw .notFound }
                    do throws(ISO.`9075`.Error) {
                        return try await Census.Store(database).days(repository: input.repository, kind: input.kind)
                    } catch {
                        throw .unreadable
                    }
                },
                catalogue: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    return try await Self.catalogue(on: database, hiding: hidden).filtered(class: input.stated, name: input.name)
                },
                entry: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    guard !Self.hides(hidden, input.repository) else { throw .notFound }
                    let found: Census.Catalogue.Entry?
                    do throws(ISO.`9075`.Error) {
                        found = try await Census.Rules(database).entry(of: input.repository, in: nil)
                    } catch {
                        throw .unreadable
                    }
                    guard let entry = found else { throw .notFound }
                    return Census.Catalogue.Entry(
                        repository: entry.repository,
                        class: entry.class,
                        depth: entry.depth,
                        description: entry.description,
                        platforms: entry.platforms,
                        embeddedTarget: entry.embeddedTarget,
                        products: entry.products,
                        takes: entry.takes.filter { !Self.hides(hidden, $0) },
                        taken: entry.taken.filter { !Self.hides(hidden, $0) }
                    )
                },
                status: { _ throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    let catalogue = try await Self.catalogue(on: database, hiding: hidden)
                    let listed = Swift.Set(catalogue.entries.map { $0.repository.underlying.lowercased() })
                    let checks: [Census.Check]
                    let exceptions: [Census.Exception.Held]
                    do throws(ISO.`9075`.Error) {
                        checks = try await Census.Store(database).checks(repository: nil, kind: nil, state: nil)
                            .filter { listed.contains($0.repository.underlying.lowercased()) }
                        exceptions = try await Census.Store(database).exceptions()
                            .filter { listed.contains($0.repository.underlying.lowercased()) }
                    } catch {
                        throw .unreadable
                    }
                    let (findings, depths) = try await Self.worklist(on: database, in: nil, hiding: hidden)
                    let signals = try await Self.signals(on: database, of: nil, hiding: hidden)
                    let work = Cardinal(Swift.UInt(Census.Worklist(findings, signals: signals, depths: depths).items.count))
                    return Census.Status(packages: Cardinal(Swift.UInt(catalogue.entries.count)), checks: checks, exceptions: exceptions, work: work)
                },
                placement: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    let placed = try await Self.placements(
                        on: database,
                        owner: input.owner,
                        repository: input.repository,
                        hiding: hidden,
                        showing: visibilities
                    )
                    if input.repository != nil, placed.isEmpty { throw .notFound }
                    let catalogue = try await Self.catalogue(on: database, hiding: hidden)
                    return placed.map { placement in
                        placement.at(depth: catalogue.entry(of: .init(placement.repository.description))?.depth)
                    }
                },
                thinning: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    if let run = input.run, try await !Self.runs(on: database).contains(where: { $0.id == run }) { throw .notFound }
                    let result: Census.Thinning
                    do throws(ISO.`9075`.Error) {
                        result = try await Census.Rules(database).thinning(in: input.run)
                    } catch {
                        throw .unreadable
                    }
                    return result.filtered(hiding: { Self.hides(hidden, $0) }, repository: input.repository)
                },
                shapes: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    if let run = input.run, try await !Self.runs(on: database).contains(where: { $0.id == run }) { throw .notFound }
                    let result: Census.Shape.Rows
                    let verdicts: [Census.Verdict]
                    do throws(ISO.`9075`.Error) {
                        result = try await Census.Rules(database).shapes(in: input.run)
                        verdicts = try await Census.Rules(database).verdicts()
                    } catch {
                        throw .unreadable
                    }
                    let report = result.report(hiding: { Self.hides(hidden, $0) }, repository: input.repository)
                    return .init(shapes: Census.Shape.judged(report.shapes, by: verdicts), unread: report.unread)
                },
                locks: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    if let run = input.run, try await !Self.runs(on: database).contains(where: { $0.id == run }) { throw .notFound }
                    let result: Census.Lock.Report
                    do throws(ISO.`9075`.Error) {
                        result = try await Census.Rules(database).locks(in: input.run)
                    } catch {
                        throw .unreadable
                    }
                    return result.filtered(hiding: { Self.hides(hidden, $0) }, repository: input.repository)
                },
                namesakes: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if let atom = input.atom, Self.hides(hidden, atom) { throw .notFound }
                    if let run = input.run, try await !Self.runs(on: database).contains(where: { $0.id == run }) { throw .notFound }
                    let result: [Census.Namesake]
                    do throws(ISO.`9075`.Error) {
                        let verdicts = try await Census.Rules(database).verdicts()
                        result = Census.Namesake.judged(try await Census.Rules(database).namesakes(in: input.run), by: verdicts)
                    } catch {
                        throw .unreadable
                    }
                    return Census.Namesake.filtered(result, hiding: { Self.hides(hidden, $0) }, atom: input.atom)
                },
                settled: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    if let run = input.run, try await !Self.runs(on: database).contains(where: { $0.id == run }) { throw .notFound }
                    let result: [Census.Settled]
                    do throws(ISO.`9075`.Error) {
                        result = try await Census.Rules(database).settled(in: input.run)
                    } catch {
                        throw .unreadable
                    }
                    return result.filter { entry in
                        guard !Self.hides(hidden, entry.repository) else { return false }
                        guard let repository = input.repository else { return true }
                        return repository.underlying.lowercased() == entry.repository.underlying.lowercased()
                    }
                },
                roles: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if let run = input.run, try await !Self.runs(on: database).contains(where: { $0.id == run }) { throw .notFound }
                    let result = input.run == nil ? try await roles.value() : try await Self.roles(on: database, in: input.run)
                    return Census.Role.filtered(result, hiding: { Self.hides(hidden, $0) }, role: input.role)
                },
                symbols: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if Self.hides(hidden, input.repository) { throw .notFound }
                    let interface: Census.Interface?
                    do throws(ISO.`9075`.Error) {
                        interface = try await Census.Store(database).interface(repository: input.repository)
                    } catch {
                        throw .unreadable
                    }
                    guard let interface else { throw .notFound }
                    return interface
                },
                coverage: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if Self.hides(hidden, input.repository) { throw .notFound }
                    let held: Census.Coverage?
                    do throws(ISO.`9075`.Error) {
                        held = try await Census.Store(database).coverage(repository: input.repository)
                    } catch {
                        throw .unreadable
                    }
                    guard let held else { throw .notFound }
                    return held
                },
                conformances: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if Self.hides(hidden, input.repository) { throw .notFound }
                    let held: Census.Conformances?
                    do throws(ISO.`9075`.Error) {
                        held = try await Census.Store(database).conformances(repository: input.repository)
                    } catch {
                        throw .unreadable
                    }
                    guard let held else { throw .notFound }
                    return held
                },
                unused: { input throws(Census.Absence) in
                    let hidden = try await Self.hidden(on: database, showing: visibilities)
                    if Self.hides(hidden, input.repository) { throw .notFound }
                    let held: Census.Unused?
                    do throws(ISO.`9075`.Error) {
                        held = try await Census.Store(database).unused(repository: input.repository)
                    } catch {
                        throw .unreadable
                    }
                    guard let held else { throw .notFound }
                    return held
                }
            )
        }
    }

    extension Census.Pages {
        static func placements<Database: ISO.`9075`.Database>(
            on database: Database,
            owner: GitHub.Owner.Login?,
            repository: Census.Repository.ID?,
            hiding hidden: Swift.Set<Census.Repository.ID>,
            showing shown: Swift.Set<GitHub.Repository.Visibility>
        ) async throws(Census.Absence) -> [Census.Placement] {
            do throws(ISO.`9075`.Error) {
                return try await Census.Store(database).placements(owner: owner, repository: repository)
                    .filter { shown.contains($0.visibility) && !hides(hidden, Census.Repository.ID($0.repository.description)) }
            } catch {
                throw .unreadable
            }
        }

        static func hiding(_ hidden: Swift.Set<Census.Repository.ID>, in burden: Census.Burden) -> Census.Burden? {
            func hides(_ name: Swift.String) -> Swift.Bool { Self.hides(hidden, package: .init(name)) }
            if hides(burden.package.underlying) { return nil }
            func shown(_ names: [Swift.String]) -> [Swift.String] { names.filter { !hides($0) } }
            return Census.Burden(
                package: burden.package,
                dependencies: burden.dependencies.filter { !hides($0.name) },
                users: burden.users.filter { !hides($0.package.underlying) }.map { user in
                    Census.Burden.User(
                        package: user.package,
                        products: user.products,
                        traits: user.traits,
                        built: shown(user.built),
                        unbuilt: shown(user.unbuilt),
                        resolved: shown(user.resolved),
                        kept: shown(user.kept)
                    )
                }
            )
        }

        static func hidden<Database: ISO.`9075`.Database>(
            on database: Database,
            showing shown: Swift.Set<GitHub.Repository.Visibility>
        ) async throws(Census.Absence) -> Swift.Set<Census.Repository.ID> {
            let placements: [Census.Placement]
            let held: [Census.Repository.ID]
            do throws(ISO.`9075`.Error) {
                placements = try await Census.Store(database).placements(owner: nil, repository: nil)
                held = try await Census.Store(database).repositories(in: nil)
            } catch {
                throw .unreadable
            }
            let placed = Swift.Set(placements.map { $0.repository.description.lowercased() })
            var hidden = Swift.Set(placements.filter { !shown.contains($0.visibility) }.map { Census.Repository.ID($0.repository.description.lowercased()) })
            if !shown.contains(.private) {
                hidden.formUnion(held.filter { !placed.contains($0.underlying.lowercased()) }.map { Census.Repository.ID($0.underlying.lowercased()) })
            }
            return hidden
        }

        static func disclosed<Database: ISO.`9075`.Database>(
            on database: Database,
            showing shown: Swift.Set<GitHub.Repository.Visibility>
        ) async throws(Census.Absence) -> Swift.Set<Swift.String>? {
            guard !shown.contains(.private) else { return nil }
            let placements: [Census.Placement]
            do throws(ISO.`9075`.Error) {
                placements = try await Census.Store(database).placements(owner: nil, repository: nil)
            } catch {
                throw .unreadable
            }
            return Swift.Set(placements.filter { shown.contains($0.visibility) }.map { $0.repository.description.lowercased() })
        }

        static func discloses(_ disclosed: Swift.Set<Swift.String>?, run: Swift.String) -> Swift.Bool {
            guard let disclosed else { return true }
            let site = "https://github.com/"
            guard run.lowercased().hasPrefix(site) else { return true }
            let parts = run.dropFirst(site.count).split(separator: "/", maxSplits: 2, omittingEmptySubsequences: false)
            guard parts.count >= 2 else { return false }
            return disclosed.contains("\(parts[0])/\(parts[1])".lowercased())
        }

        static func hides(_ hidden: Swift.Set<Census.Repository.ID>, _ repository: Census.Repository.ID) -> Swift.Bool {
            hidden.contains(Census.Repository.ID(repository.underlying.lowercased()))
        }

        static func hides(_ hidden: Swift.Set<Census.Repository.ID>, package: Census.Package.ID) -> Swift.Bool {
            let parts = package.underlying.lowercased().split(separator: "/", maxSplits: 2, omittingEmptySubsequences: false)
            guard parts.count >= 2 else { return false }
            return hidden.contains(Census.Repository.ID("\(parts[0])/\(parts[1])"))
        }

        static func catalogue<Database: ISO.`9075`.Database>(
            on database: Database,
            hiding hidden: Swift.Set<Census.Repository.ID>
        ) async throws(Census.Absence) -> Census.Catalogue {
            let catalogue: Census.Catalogue
            do throws(ISO.`9075`.Error) {
                catalogue = try await Census.Rules(database).catalogue(in: nil)
            } catch {
                throw .unreadable
            }
            return catalogue.without { hides(hidden, $0) }
        }

        static func findings<Database: ISO.`9075`.Database>(
            on database: Database,
            of rules: [Census.Rule],
            in run: Census.Run.ID?,
            hiding hidden: Swift.Set<Census.Repository.ID>
        ) async throws(Census.Absence) -> [Census.Finding] {
            if let run, try await !runs(on: database).contains(where: { $0.id == run }) { throw .notFound }
            let found: [Census.Finding]
            do throws(ISO.`9075`.Error) {
                found = try await Census.Rules(database).findings(of: rules, in: run)
            } catch {
                throw .unreadable
            }
            return found.filter { finding in !Self.hides(hidden, package: finding.package) }
        }

        static func worklist<Database: ISO.`9075`.Database>(
            on database: Database,
            in run: Census.Run.ID?,
            hiding hidden: Swift.Set<Census.Repository.ID>
        ) async throws(Census.Absence) -> (findings: [Census.Finding], depths: [Census.Package.ID: Swift.Int]) {
            if let run, try await !runs(on: database).contains(where: { $0.id == run }) { throw .notFound }
            let found: (findings: [Census.Finding], depths: [Census.Package.ID: Swift.Int])
            do throws(ISO.`9075`.Error) {
                found = try await Census.Rules(database).work(in: run)
            } catch {
                throw .unreadable
            }
            return (found.findings.filter { finding in !Self.hides(hidden, package: finding.package) }, found.depths)
        }

        static func signals<Database: ISO.`9075`.Database>(
            on database: Database,
            of repository: Census.Repository.ID?,
            hiding hidden: Swift.Set<Census.Repository.ID>
        ) async throws(Census.Absence) -> [Census.Signal.Found] {
            let shown = try await shown(on: database, hiding: hidden)
            do throws(ISO.`9075`.Error) {
                return try await Census.Store(database).signals(repository: repository)
                    .filter { shown.contains($0.repository.underlying.lowercased()) }
            } catch {
                throw .unreadable
            }
        }

        static func shown<Database: ISO.`9075`.Database>(
            on database: Database,
            hiding hidden: Swift.Set<Census.Repository.ID>
        ) async throws(Census.Absence) -> Swift.Set<Swift.String> {
            let repositories: [Census.Repository.ID]
            do throws(ISO.`9075`.Error) {
                repositories = try await Census.Store(database).repositories(in: nil)
            } catch {
                throw .unreadable
            }
            return Swift.Set(repositories.filter { !hides(hidden, $0) }.map { $0.underlying.lowercased() })
        }

        static func runs<Database: ISO.`9075`.Database>(on database: Database) async throws(Census.Absence) -> [Census.Run] {
            do throws(ISO.`9075`.Error) {
                return try await Census.Store(database).runs()
            } catch {
                throw .unreadable
            }
        }

        static func roles<Database: ISO.`9075`.Database>(on database: Database, in run: Census.Run.ID?) async throws(Census.Absence) -> [Census.Role] {
            do throws(ISO.`9075`.Error) {
                return try await Census.Rules(database).roles(in: run)
            } catch {
                throw .unreadable
            }
        }

        static func holds<Database: ISO.`9075`.Database>(
            _ repository: Census.Repository.ID,
            on database: Database,
            in run: Census.Run.ID?
        ) async throws(Census.Absence) -> Swift.Bool {
            let repositories: [Census.Repository.ID]
            do throws(ISO.`9075`.Error) {
                repositories = try await Census.Store(database).repositories(in: run)
            } catch {
                throw .unreadable
            }
            return repositories.contains { $0.underlying.lowercased() == repository.underlying.lowercased() }
        }
    }
#endif
