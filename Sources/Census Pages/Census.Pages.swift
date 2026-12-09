#if ISO_9075
    public import Cardinal
    public import Census
    import Census_Rules
    import Census_Store
    public import GitHub
    public import ISO_9075_Call_Level_Interface
    public import Tagged

    extension Census.Pages {
        /// The census's pages answered over `database`, leaving out every package of the repositories `hidden` names: a
        /// repository the fleet's rules read, but whose packages are not public, and every check and lint count of one.
        /// Checks and lint counts are answered only for the repositories the latest run holds, so a repository retired,
        /// renamed or made private leaves them; with no run stored there are none. A run or a repository that is not
        /// held, or is hidden, is not found; a repository with no check or count has none.
        ///
        /// The sweeps are answered with the size of the database in bytes, as `measuring` gives it; none without it.
        ///
        /// Where a repository is held is answered for the repositories whose visibility `showing` names, and for no
        /// hidden one: public ones alone unless the caller, which knows who asks, names more. A repository not shown is
        /// not found, as one that is not placed. A repository placed and shown that no run holds has a work list with
        /// nothing in it.
        public init<Database: ISO.`9075`.Database>(
            _ database: Database,
            hiding hidden: Swift.Set<Census.Repository.ID>,
            showing visibilities: Swift.Set<GitHub.Repository.Visibility> = [.public],
            measuring size: (@Sendable () async -> Cardinal?)? = nil
        ) {
            let catalogues = Kept<Swift.String, Census.Catalogue>()
            let works = Kept<Census.Run.ID, Cardinal>()
            let statuses = Kept<Swift.String, Census.Status>()
            self.init(
                worklist: { input throws(Census.Absence) in
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    let (findings, depths) = try await Self.worklist(on: database, in: input.run, hiding: hidden)
                    let shown =
                        input.repository.map { repository in
                            findings.filter { Census.Package.lies($0.package, in: repository) }
                        } ?? findings
                    // WHY: signals are of the latest sweeps, so a work list of an earlier run has none.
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
                    try await Self.findings(on: database, of: input.rule.map { [$0] } ?? Census.Rule.allCases, in: input.run, hiding: hidden)
                },
                runs: { _ throws(Census.Absence) in
                    try await Self.runs(on: database)
                },
                checks: { input throws(Census.Absence) in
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
                    let sweeps: [Census.Sweep.Held]
                    do throws(ISO.`9075`.Error) {
                        sweeps = try await Census.Store(database).sweeps(kind: input.kind, sweep: input.sweep)
                    } catch {
                        throw .unreadable
                    }
                    if input.sweep != nil, sweeps.isEmpty { throw .notFound }
                    return Census.Sweeps(database: await size?(), sweeps: sweeps)
                },
                harness: { input throws(Census.Absence) in
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    do throws(ISO.`9075`.Error) {
                        return try await Census.Store(database)
                            .harness(repository: input.repository, tool: input.tool)
                            .filter { !Self.hides(hidden, $0.repository) }
                    } catch {
                        throw .unreadable
                    }
                },
                traits: { input throws(Census.Absence) in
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
                counts: { input throws(Census.Absence) in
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
                    if Self.hides(hidden, input.repository) { throw .notFound }
                    do throws(ISO.`9075`.Error) {
                        return try await Census.Store(database).results(repository: input.repository, kind: input.kind)
                    } catch {
                        throw .unreadable
                    }
                },
                days: { input throws(Census.Absence) in
                    if Self.hides(hidden, input.repository) { throw .notFound }
                    do throws(ISO.`9075`.Error) {
                        return try await Census.Store(database).days(repository: input.repository, kind: input.kind)
                    } catch {
                        throw .unreadable
                    }
                },
                catalogue: { input throws(Census.Absence) in
                    try await Self.catalogue(on: database, hiding: hidden, keeping: catalogues).filtered(class: input.stated, name: input.name)
                },
                entry: { input throws(Census.Absence) in
                    guard let entry = try await Self.catalogue(on: database, hiding: hidden, keeping: catalogues).entry(of: input.repository) else {
                        throw .notFound
                    }
                    return entry
                },
                status: { _ throws(Census.Absence) in
                    let latest = try await Self.runs(on: database).map(\.id).max { $0.underlying < $1.underlying }
                    let sweep: Census.Sweep.ID?
                    do throws(ISO.`9075`.Error) {
                        sweep = try await Census.Store(database).sweeps(kind: nil, sweep: nil).first?.id
                    } catch {
                        throw .unreadable
                    }
                    let revision = "\(latest?.underlying ?? 0):\(sweep?.underlying ?? 0)"
                    return try await statuses.value(of: revision) { () async throws(Census.Absence) in
                        let catalogue = try await Self.catalogue(on: database, hiding: hidden, keeping: catalogues)
                        let listed = Swift.Set(catalogue.entries.map { $0.repository.underlying.lowercased() })
                        let checks: [Census.Check]
                        do throws(ISO.`9075`.Error) {
                            checks = try await Census.Store(database).checks(repository: nil, kind: nil, state: nil)
                                .filter { listed.contains($0.repository.underlying.lowercased()) }
                        } catch {
                            throw .unreadable
                        }
                        // WHY: the work list takes seconds to read; its length is kept with the run it was read at.
                        let work: Cardinal
                        if let latest {
                            work = try await works.value(of: latest) { () async throws(Census.Absence) in
                                let (findings, depths) = try await Self.worklist(on: database, in: nil, hiding: hidden)
                                let signals = try await Self.signals(on: database, of: nil, hiding: hidden)
                                return Cardinal(Swift.UInt(Census.Worklist(findings, signals: signals, depths: depths).items.count))
                            }
                        } else {
                            let (findings, depths) = try await Self.worklist(on: database, in: nil, hiding: hidden)
                            let signals = try await Self.signals(on: database, of: nil, hiding: hidden)
                            work = Cardinal(Swift.UInt(Census.Worklist(findings, signals: signals, depths: depths).items.count))
                        }
                        return Census.Status(packages: Cardinal(Swift.UInt(catalogue.entries.count)), checks: checks, work: work)
                    }
                },
                placement: { input throws(Census.Absence) in
                    let placed = try await Self.placements(
                        on: database,
                        owner: input.owner,
                        repository: input.repository,
                        hiding: hidden,
                        showing: visibilities
                    )
                    if input.repository != nil, placed.isEmpty { throw .notFound }
                    let catalogue = try await Self.catalogue(on: database, hiding: hidden, keeping: catalogues)
                    return placed.map { placement in
                        placement.at(depth: catalogue.entry(of: .init(placement.repository.description))?.depth)
                    }
                }
            )
        }
    }

    extension Census.Pages {
        /// The placements held, of every owner or of `owner`, of every repository or of `repository`, whose visibility
        /// `shown` names and that `hidden` does not name.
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

        /// Whether `hidden` names `repository`, compared as GitHub compares names.
        static func hides(_ hidden: Swift.Set<Census.Repository.ID>, _ repository: Census.Repository.ID) -> Swift.Bool {
            hidden.contains { $0.underlying.lowercased() == repository.underlying.lowercased() }
        }

        /// The catalogue of the latest run without the repositories `hidden` names; empty when no run is stored. It is
        /// read once per run and placement timestamp: `kept` holds it until a later run or placement sync is stored.
        static func catalogue<Database: ISO.`9075`.Database>(
            on database: Database,
            hiding hidden: Swift.Set<Census.Repository.ID>,
            keeping kept: Kept<Swift.String, Census.Catalogue>
        ) async throws(Census.Absence) -> Census.Catalogue {
            guard let latest = try await runs(on: database).map(\.id).max(by: { $0.underlying < $1.underlying }) else { return Census.Catalogue([]) }
            let placedAt: Int64?
            do throws(ISO.`9075`.Error) {
                placedAt = try await Census.Store(database).placed()
            } catch {
                throw .unreadable
            }
            let revision = "\(latest.underlying):\(placedAt ?? 0)"
            return try await kept.value(of: revision) { () async throws(Census.Absence) in
                let catalogue: Census.Catalogue
                do throws(ISO.`9075`.Error) {
                    catalogue = try await Census.Rules(database).catalogue(in: latest)
                } catch {
                    throw .unreadable
                }
                return catalogue.without { hides(hidden, $0) }
            }
        }

        /// What `rules` find in `run`, or in the latest run, without the packages of the hidden repositories. A run that
        /// is not held is not found.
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
            return found.filter { finding in !hidden.contains { Census.Package.lies(finding.package, in: $0) } }
        }

        /// What every rule finds in `run`, or in the latest run, outside the repositories `hidden` names, and the depth
        /// of each package of its graph.
        static func worklist<Database: ISO.`9075`.Database>(
            on database: Database,
            in run: Census.Run.ID?,
            hiding hidden: Swift.Set<Census.Repository.ID>
        ) async throws(Census.Absence) -> (findings: [Census.Finding], depths: [Census.Package.ID: Swift.Int]) {
            if let run, try await !runs(on: database).contains(where: { $0.id == run }) { throw .notFound }
            let found: (findings: [Census.Finding], kinds: [Census.Kind], depths: [Census.Package.ID: Swift.Int])
            do throws(ISO.`9075`.Error) {
                found = try await Census.Rules(database).worklist(in: run)
            } catch {
                throw .unreadable
            }
            return (found.findings.filter { finding in !hidden.contains { Census.Package.lies(finding.package, in: $0) } }, found.depths)
        }

        /// The signals held, of every repository or of `repository`, outside the repositories `hidden` names and those
        /// the latest run does not hold.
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

        /// The repositories, lowercased, that the latest run holds and `hidden` does not name: those whose checks and
        /// lint counts are shown.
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

        /// The runs stored, oldest first.
        static func runs<Database: ISO.`9075`.Database>(on database: Database) async throws(Census.Absence) -> [Census.Run] {
            do throws(ISO.`9075`.Error) {
                return try await Census.Store(database).runs()
            } catch {
                throw .unreadable
            }
        }

        /// Whether `run`, or the latest run, read `repository`, so that a repository with nothing to do is told apart
        /// from one the census never read.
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
