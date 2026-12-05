#if ISO_9075
    public import Census
    import Census_Rules
    import Census_Store
    public import ISO_9075_Call_Level_Interface
    public import Tagged

    extension Census.Pages {
        /// The census's pages answered over `database`, leaving out every package of the repositories `hidden` names: a
        /// repository the fleet's rules read, but whose packages are not public, and every check and lint count of one. A
        /// run or a repository that is not held, or is hidden, is not found; a repository with no check or count has
        /// none.
        public init<Database: ISO.`9075`.Database>(_ database: Database, hiding hidden: Swift.Set<Census.Repository.ID>) {
            self.init(
                worklist: { input throws(Census.Absence) in
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    let findings = try await Self.findings(on: database, of: Census.Rule.allCases, in: input.run, hiding: hidden)
                    let shown =
                        input.repository.map { repository in
                            findings.filter { Census.Package.lies($0.package, in: repository) }
                        } ?? findings
                    if let repository = input.repository, shown.isEmpty, try await !Self.holds(repository, on: database, in: input.run) {
                        throw .notFound
                    }
                    return Census.Worklist(shown)
                },
                findings: { input throws(Census.Absence) in
                    try await Self.findings(on: database, of: input.rule.map { [$0] } ?? Census.Rule.allCases, in: input.run, hiding: hidden)
                },
                runs: { _ throws(Census.Absence) in
                    try await Self.runs(on: database)
                },
                checks: { input throws(Census.Absence) in
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    do throws(ISO.`9075`.Error) {
                        return try await Census.Store(database)
                            .checks(repository: input.repository, kind: input.kind, state: input.state)
                            .filter { !Self.hides(hidden, $0.repository) }
                    } catch {
                        throw .unreadable
                    }
                },
                lint: { input throws(Census.Absence) in
                    if let repository = input.repository, Self.hides(hidden, repository) { throw .notFound }
                    do throws(ISO.`9075`.Error) {
                        return try await Census.Store(database)
                            .lint(repository: input.repository, tool: input.tool)
                            .filter { !Self.hides(hidden, $0.repository) }
                    } catch {
                        throw .unreadable
                    }
                }
            )
        }
    }

    extension Census.Pages {
        /// Whether `hidden` names `repository`, compared as GitHub compares names.
        static func hides(_ hidden: Swift.Set<Census.Repository.ID>, _ repository: Census.Repository.ID) -> Swift.Bool {
            hidden.contains { $0.underlying.lowercased() == repository.underlying.lowercased() }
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
