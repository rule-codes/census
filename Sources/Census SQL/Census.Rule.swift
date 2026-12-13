#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged
    import GitHub

    extension Census.Rule {
        public static func statement(
            for rule: Census.Rule,
            in run: Census.Run.ID
        ) -> Census.Finding.Statement? {
            switch rule {
            case .packageCycle, .kindPackage, .unnamedTrait, .unneededTrait: nil
            case .duplicatePath: duplicatePath(in: run)
            case .gluePackage: gluePackage(in: run)
            case .unreadManifest: unreadManifest(in: run)
            case .classPlacement: classPlacement(in: run)
            case .privateDependency: privateDependency(in: run)
            case .upstreamFork: upstreamFork(in: run)
            case .productBoundary: productBoundary(in: run)
            case .duplicateDownstream: duplicateDownstream(in: run)
            case .staleFork: staleFork(in: run)
            case .frozenLayoutChange: frozenLayoutChange(in: run)
            }
        }

        static func placed(in run: Census.Run.ID) -> ISO.`9075`.Fragment {
            let libraries = Census.Repository.Class.libraries
                .map { stated -> ISO.`9075`.Fragment in "\(bind: stated.description)" }
                .joined(separator: ", ")
            return """
                "placed" AS MATERIALIZED (
                    SELECT r."id" AS "id", m."origin" AS "origin", r."repository" AS "repository", r."concept" AS "concept",
                        r."class" AS "class"
                    FROM \(Census.Revision.Record.self) r
                    JOIN \(Census.Run.Member.self) m ON m."revision" = r."id" AND m."run" = \(bind: run.underlying)
                    WHERE r."class" IN (\(libraries))
                )
                """
        }

        static func unextended(_ alias: String) -> ISO.`9075`.Fragment {
            """
            \(raw: alias)."class" <> \(bind: Census.Repository.Class.extensions.rawValue)
            """
        }

        static func rooted(_ alias: String) -> ISO.`9075`.Fragment {
            """
            JOIN \(Census.Package.Record.self) o
                ON o."revision" = \(raw: alias)."revision" AND o."package" = \(raw: alias)."package" AND NOT o."isNested"
            """
        }

        static func shipped(_ alias: String) -> ISO.`9075`.Fragment {
            """
            \(raw: alias)."kind" = 'regular' AND \(raw: alias)."exposed" AND NOT \(suffix("\(alias).\"name\"", " Test Support"))
            """
        }

        static func suffix(_ column: String, _ suffix: String) -> ISO.`9075`.Fragment {
            // swift-linter:disable:next string utf8 scanning
            // REASON: SQL LENGTH counts characters, not bytes, so the suffix is counted the same way.
            let length = suffix.unicodeScalars.count
            return """
                (LENGTH(\(raw: column)) >= \(raw: "\(length)") AND SUBSTR(\(raw: column), LENGTH(\(raw: column)) - \(raw: "\(length - 1)")) = \(bind: suffix))
                """
        }

        static var takes: ISO.`9075`.Fragment {
            """
            "takes" AS (
                SELECT d."revision" AS "source", d."package" AS "package", d."identity" AS "identity", t."id" AS "target",
                    t."repository" AS "into", o."isNested" AS "nested",
                    MAX(CASE WHEN e."traits" = '[]' THEN 1 ELSE 0 END) AS "ungated"
                FROM \(Census.Requirement.Record.self) e
                JOIN \(Census.Target.Record.self) g
                    ON g."revision" = e."revision" AND g."package" = e."package" AND g."name" = e."target"
                JOIN \(Census.Dependency.Record.self) d
                    ON d."revision" = e."revision" AND d."package" = e."package" AND d."identity" = LOWER(e."provider")
                JOIN "placed" r ON r."id" = d."revision"
                JOIN \(Census.Package.Record.self) o
                    ON o."revision" = d."revision" AND o."package" = d."package" AND NOT o."isFixture"
                JOIN "placed" t ON t."origin" = d."repository"
                WHERE e."kind" = \(bind: Census.Requirement.Kind.product.rawValue)
                    AND g."kind" = 'regular' AND NOT \(suffix(#"g."name""#, " Test Support")) AND t."id" <> d."revision"
                GROUP BY d."revision", d."package", d."identity", t."id", t."repository", o."isNested"
            )
            """
        }

        static var own: ISO.`9075`.Fragment {
            """
            "own" AS MATERIALIZED (
                SELECT DISTINCT y."revision" AS "revision", y."package" AS "package", y."path" AS "path",
                    y."requirements" AS "requirements", y."kind" AS "kind", y."cases" AS "cases", y."claimed" AS "claimed",
                    y."concept" AS "concept", y."enclosing" AS "enclosing"
                FROM \(Census.Declaration.Record.self) y
                JOIN "placed" r ON r."id" = y."revision"
                \(rooted("y"))
                JOIN \(Census.Target.Record.self) g
                    ON g."revision" = y."revision" AND g."package" = y."package" AND g."name" = y."target"
                WHERE \(shipped("g"))
            )
            """
        }

        static var glue: ISO.`9075`.Fragment {
            """
            "glue" AS MATERIALIZED (
                SELECT o."revision" AS "revision", o."package" AS "package"
                FROM \(Census.Package.Record.self) o
                JOIN "placed" r ON r."id" = o."revision"
                WHERE NOT o."isNested" AND \(unextended("r"))
                    AND EXISTS (
                        SELECT 1 FROM \(Census.Target.Record.self) g
                        WHERE g."revision" = o."revision" AND g."package" = o."package" AND g."members" > 0
                            AND \(shipped("g"))
                    )
                    AND NOT EXISTS (
                        SELECT 1 FROM "own" y
                        WHERE y."revision" = o."revision" AND y."package" = o."package"
                            AND NOT (y."kind" = \(bind: Census.Declaration.Kind.enum.rawValue) AND y."cases" = 0)
                    )
            )
            """
        }

        static func duplicatePath(in run: Census.Run.ID) -> Census.Finding.Statement {
            let rule = Census.Rule.duplicatePath.rawValue
            let macro = Census.Declaration.Kind.macro.rawValue
            let declared =
                Own
                .where { y in y.kind.neq(macro) && y.enclosing.neq("") }
                .distinct()
                .select { y in
                    let claimed: some SQL::SQL.Query.Expression<Int> = SQL::SQL.Case<Bool, Int>().when(y.claimed, then: 1).else(0)
                    return Declared.Columns(package: y.package, path: y.path, requirements: y.requirements, claimed: claimed)
                }
            let counted =
                Declared
                .group { ($0.path, $0.requirements) }
                .select { d in
                    let claimants: some SQL::SQL.Query.Expression<Int> = d.claimed.sum() ?? 0
                    return Counted.Columns(path: d.path, requirements: d.requirements, packages: d.package.count(), claimants: claimants)
                }
            let joined = Declared.join(Counted.all) { d, c in d.path.eq(c.path) && d.requirements.eq(c.requirements) }
            let shared = joined.where { _, c in c.packages.gt(1) }
            let disputed = shared.where { d, c in d.claimed.eq(0) || c.claimants.gt(1) }
            let found = disputed.select { d, _ in
                let condition: some SQL::SQL.Query.Expression<Swift.String> = SQL::SQL.Case<Bool, Swift.String>()
                    .when(d.requirements.eq(""), then: d.path)
                    .else(d.path + " where " + d.requirements)
                return Census.Finding.Record.Columns(rule: rule, package: d.package, detail: condition)
            }
            return SQL.Expression(
                SQL::SQL.With {
                    Own.statement(in: run).materialized()
                    declared
                    counted
                } query: {
                    found
                }
            )
        }

        static func shipping(_ package: Census.Package.Record.TableColumns) -> some SQL::SQL.Query.Expression<Bool> {
            Census.Target.Record
                .where { g in
                    let same: some SQL::SQL.Query.Expression<Bool> = g.revision.eq(package.revision) && g.package.eq(package.package)
                    return same && g.members.gt(0)
                }
                .where { g in Census.Target.Record.shipped(g) }
                .exists()
        }

        static func owning(_ package: Census.Package.Record.TableColumns) -> some SQL::SQL.Query.Expression<Bool> {
            let enumeration = Census.Declaration.Kind.enum.rawValue
            return
                Own
                .where { y in
                    let same: some SQL::SQL.Query.Expression<Bool> = y.revision.eq(package.revision) && y.package.eq(package.package)
                    let empty: some SQL::SQL.Query.Expression<Bool> = y.kind.eq(enumeration) && y.cases.eq(0)
                    return same && !empty
                }
                .exists()
        }

        static func glued(_ taking: Census.Rule.Takes.TableColumns) -> some SQL::SQL.Query.Expression<Bool> {
            let extensions = Census.Repository.Class.extensions.rawValue
            return Census.Package.Record
                .join(Census.Revision.Record.all) { o, r in r.id.eq(o.revision) && r.class.neq(extensions) }
                .where { o, _ in o.revision.eq(taking.source) && o.package.eq(taking.package) }
                .where { o, _ in !o.isNested && shipping(o) }
                .where { o, _ in !owning(o) }
                .exists()
        }

        static func gluePackage(in run: Census.Run.ID) -> Census.Finding.Statement {
            let rule = Census.Rule.gluePackage.rawValue
            let libraries = Census.Repository.Class.libraries.map { Swift.String?.some($0.description) }
            let extensions = Census.Repository.Class.extensions.rawValue
            let revised = Census.Package.Record
                .join(Census.Revision.Record.all) { o, r in r.id.eq(o.revision) && r.class.in(libraries) }
            let members = revised.where { o, r in r.id.in(Census.Run.Member.revisions(in: run)) && !o.isNested }
            let unextended = members.where { _, r in r.class.neq(extensions) }
            let membered = unextended.where { o, _ in shipping(o) }
            let glue = membered.where { o, _ in !owning(o) }
            let found = glue.select { o, r in Census.Finding.Record.Columns(rule: rule, package: o.package, detail: r.concept) }
            return SQL.Expression(
                SQL::SQL.With {
                    Own.statement(in: run).materialized()
                } query: {
                    found
                }
            )
        }

        static func unreadManifest(in run: Census.Run.ID) -> Census.Finding.Statement {
            let libraries = Census.Repository.Class.libraries.map { Swift.String?.some($0.description) }
            let rule = Census.Rule.unreadManifest.rawValue
            let revised = Census.Failure.Record
                .join(Census.Revision.Record.all) { f, r in r.id.eq(f.revision) && r.class.in(libraries) }
            let members = revised.join(Census.Run.Member.all) { _, r, m in m.revision.eq(r.id) && m.run.eq(run.underlying) }
            let read = members.where { f, _, _ in !f.isFixture }
            let rows = read.select { f, _, _ in Census.Finding.Record.Columns(rule: rule, package: f.package, detail: f.reason) }
            return SQL.Expression(rows)
        }

        static func high(_ package: Census.Package.Record.TableColumns) -> some SQL::SQL.Query.Expression<Bool> {
            let atom = Census.Repository.Class.atom.rawValue
            return
                Takes
                .join(Census.Revision.Record.all.as(Held.self)) { e, t in t.id.eq(e.target) }
                .where { e, _ in e.source.eq(package.revision) && e.package.eq(package.package) }
                .where { _, t in t.class.neq(atom) }
                .exists()
        }

        static func placed(_ dependency: Census.Dependency.Record.TableColumns, in run: Census.Run.ID) -> some SQL::SQL.Query.Expression<Bool> {
            let libraries = Census.Repository.Class.libraries.map { Swift.String?.some($0.description) }
            return Census.Run.Member.all.as(Origin.self)
                .join(Census.Revision.Record.all.as(Held.self)) { n, t in t.id.eq(n.revision) && t.class.in(libraries) }
                .where { n, _ in n.run.eq(run.underlying) && n.origin.eq(dependency.repository) }
                .exists()
        }

        static func external(_ package: Census.Package.Record.TableColumns, in run: Census.Run.ID) -> some SQL::SQL.Query.Expression<Bool> {
            let product = Census.Requirement.Kind.product.rawValue
            let targeted = Census.Requirement.Record
                .join(Census.Target.Record.all) { e, g in
                    let same: some SQL::SQL.Query.Expression<Bool> = g.revision.eq(e.revision) && g.package.eq(e.package)
                    return same && g.name.eq(e.target)
                }
            let depended = targeted.join(Census.Dependency.Record.all) { e, _, d in
                let same: some SQL::SQL.Query.Expression<Bool> = d.revision.eq(e.revision) && d.package.eq(e.package)
                return same && e.provider.lower().eq(d.identity)
            }
            let owned = depended.where { e, _, _ in e.revision.eq(package.revision) && e.package.eq(package.package) }
            let products = owned.where { e, g, _ in e.kind.eq(product) && Census.Target.Record.regular(g) }
            let outside = products.where { _, _, d in d.repository.isNot(nil) && !placed(d, in: run) }
            return outside.exists()
        }

        static func primary(
            _ package: Census.Package.Record.TableColumns,
            of revision: Census.Revision.Record.TableColumns
        ) -> some SQL::SQL.Query.Expression<Bool> {
            Census.Target.Record
                .where { c in c.revision.eq(package.revision) && c.package.eq(package.package) }
                .where { c in Census.Target.Record.shipped(c) && c.concept.eq(revision.concept) }
                .exists()
        }

        static func declared(_ module: Census.Import.Record.TableColumns) -> some SQL::SQL.Query.Expression<Bool> {
            Census.Requirement.Record
                .where { e in
                    let same: some SQL::SQL.Query.Expression<Bool> = e.revision.eq(module.revision) && e.package.eq(module.package)
                    return same && e.target.eq(module.target)
                }
                .where { e in e.name.replace(" ", "_").eq(module.module) }
                .exists()
        }

        static func framework(
            _ package: Census.Package.Record.TableColumns,
            of revision: Census.Revision.Record.TableColumns
        ) -> some SQL::SQL.Query.Expression<Bool> {
            let frameworks = Census.Import.frameworks.sorted()
            let imported = Census.Import.Record
                .join(Census.Target.Record.all) { i, g in
                    let same: some SQL::SQL.Query.Expression<Bool> = g.revision.eq(i.revision) && g.package.eq(i.package)
                    return same && g.name.eq(i.target)
                }
            let owned = imported.where { i, _ in i.revision.eq(package.revision) && i.package.eq(package.package) }
            let shipped = owned.where { i, g in Census.Target.Record.shipped(g) && i.module.in(frameworks) }
            let conceived = shipped.where { _, g in g.concept.eq(revision.concept) || !primary(package, of: revision) }
            let undeclared = conceived.where { i, _ in !declared(i) }
            return undeclared.exists()
        }

        static func exposing(_ package: Census.Package.Record.TableColumns) -> some SQL::SQL.Query.Expression<Bool> {
            Census.Target.Record
                .where { g in g.revision.eq(package.revision) && g.package.eq(package.package) }
                .where { g in Census.Target.Record.shipped(g) }
                .exists()
        }

        static func classPlacement(in run: Census.Run.ID) -> Census.Finding.Statement {
            let rule = Census.Rule.classPlacement.rawValue
            let atom = Census.Repository.Class.atom.rawValue
            let composition = Census.Repository.Class.composition.rawValue
            let revised = Census.Package.Record
                .join(Census.Revision.Record.all) { o, r in r.id.eq(o.revision) && r.class.eq(composition) }
            let members = revised.where { o, r in r.id.in(Census.Run.Member.revisions(in: run)) && !o.isNested }
            let low = members.where { o, _ in !high(o) }
            let inside = low.where { o, _ in !external(o, in: run) }
            let native = inside.where { o, r in !framework(o, of: r) }
            let exposed = native.where { o, _ in exposing(o) }
            let rows = exposed.select { o, _ in Census.Finding.Record.Columns(rule: rule, package: o.package, detail: atom) }
            return SQL.Expression(
                SQL::SQL.With {
                    Takes.statement(in: run)
                } query: {
                    rows
                }
            )
        }

        static func privateDependency(in run: Census.Run.ID) -> Census.Finding.Statement {
            let rule = Census.Rule.privateDependency.rawValue
            let visible = GitHub.Repository.Visibility.public.rawValue
            let members = Census.Dependency.Record
                .join(Census.Run.Member.all) { d, m in m.revision.eq(d.revision) && m.run.eq(run.underlying) }
            let packaged = members.join(Census.Package.Record.all) { d, _, o in
                let same: some SQL::SQL.Query.Expression<Bool> = o.revision.eq(d.revision) && o.package.eq(d.package)
                return same && !o.isFixture
            }
            let held = packaged.join(Census.Placement.Record.all.as(Holder.self)) { _, m, _, s in
                let slug: some SQL::SQL.Query.Expression<Swift.String> = s.owner + "/" + s.name.lower()
                return m.origin.eq(slug) && s.visibility.eq(visible)
            }
            let taken = held.join(Census.Placement.Record.all.as(Held.self)) { d, _, _, _, t in
                let slug: some SQL::SQL.Query.Expression<Swift.String> = t.owner + "/" + t.name.lower()
                return d.repository.eq(slug) && t.visibility.neq(visible)
            }
            let rows = taken.distinct().select { d, _, _, _, _ in
                let detail: some SQL::SQL.Query.Expression<Swift.String> = d.repository ?? ""
                return Census.Finding.Record.Columns(rule: rule, package: d.package, detail: detail)
            }
            return SQL.Expression(rows)
        }

        static func downstream(in run: Census.Run.ID) -> ISO.`9075`.Fragment {
            let classes = Census.Repository.Class.downstream
                .map { stated -> ISO.`9075`.Fragment in "\(bind: stated.description)" }
                .joined(separator: ", ")
            return """
                "downstream" AS MATERIALIZED (
                    SELECT r."id" AS "id", m."origin" AS "origin", r."repository" AS "repository", r."class" AS "class"
                    FROM \(Census.Revision.Record.self) r
                    JOIN \(Census.Run.Member.self) m ON m."revision" = r."id" AND m."run" = \(bind: run.underlying)
                    WHERE r."class" IN (\(classes))
                )
                """
        }

        static func upstreamFork(in run: Census.Run.ID) -> Census.Finding.Statement {
            let rule = Census.Rule.upstreamFork.rawValue
            let fork = Census.Repository.Class.fork.rawValue
            let members = Census.Dependency.Record
                .join(Census.Run.Member.all) { d, m in m.revision.eq(d.revision) && m.run.eq(run.underlying) }
            let revised = members.join(Census.Revision.Record.all) { d, _, r in r.id.eq(d.revision) }
            let packaged = revised.join(Census.Package.Record.all) { d, _, _, o in
                let same: some SQL::SQL.Query.Expression<Bool> = o.revision.eq(d.revision) && o.package.eq(d.package)
                return same && !o.isFixture
            }
            let unforked = packaged.where { d, _, r, _ in
                let other: some SQL::SQL.Query.Expression<Bool> = r.class.is(nil) || r.class.neq(fork)
                return d.repository.isNot(nil) && other
            }
            let upstream = unforked.join(Census.Placement.Record.all) { d, _, _, _, f in
                let forked: some SQL::SQL.Query.Expression<Bool> = f.class.eq(fork) && !f.archived
                let stated: some SQL::SQL.Query.Expression<Swift.String> = (f.upstream ?? "").lower().replace(".git", "")
                let taken: some SQL::SQL.Query.Expression<Swift.String> = "https://github.com/" + (d.repository ?? "")
                return forked && f.upstream.isNot(nil) && stated.eq(taken)
            }
            let fromUpstream = upstream.distinct().select { d, _, _, _, f in
                let detail: some SQL::SQL.Query.Expression<Swift.String> = (d.repository ?? "") + " -> " + f.owner + "/" + f.name
                return Census.Finding.Record.Columns(rule: rule, package: d.package, detail: detail)
            }
            let itself = unforked.join(Census.Placement.Record.all) { d, _, _, _, f in
                let forked: some SQL::SQL.Query.Expression<Bool> = f.class.eq(fork) && !f.archived
                let slug: some SQL::SQL.Query.Expression<Swift.String> = (f.owner + "/" + f.name).lower()
                return forked && d.repository.lower().eq(slug)
            }
            let fromFork = itself.distinct().select { d, _, _, _, f in
                let detail: some SQL::SQL.Query.Expression<Swift.String> = f.owner + "/" + f.name + " (the fork itself)"
                return Census.Finding.Record.Columns(rule: rule, package: d.package, detail: detail)
            }
            return SQL.Expression(fromUpstream.union(fromFork))
        }

        static func staleFork(in run: Census.Run.ID) -> Census.Finding.Statement {
            let rule = Census.Rule.staleFork.description
            let fork = Census.Repository.Class.fork.description
            let members = Census.Package.Record
                .join(Census.Run.Member.all) { o, m in m.revision.eq(o.revision) && m.run.eq(run.underlying) }
            let placed = members.join(Census.Placement.Record.all) { _, m, f in
                let slug: some SQL::SQL.Query.Expression<Swift.String> = f.owner + "/" + f.name.lower()
                let forked: some SQL::SQL.Query.Expression<Bool> = f.class.eq(fork) && !f.archived
                return m.origin.eq(slug) && forked
            }
            let stated = placed.where { _, _, f in
                let known: some SQL::SQL.Query.Expression<Bool> = f.upstream.isNot(nil) && f.matches.isNot(nil)
                return known && f.latest.isNot(nil)
            }
            let stale = stated.where { _, _, f in f.matches.neq(f.latest) }
            let rows = stale.distinct().select { o, _, f in
                let upstream: some SQL::SQL.Query.Expression<Swift.String> = f.upstream ?? ""
                let matches: some SQL::SQL.Query.Expression<Swift.String> = f.matches ?? ""
                let latest: some SQL::SQL.Query.Expression<Swift.String> = f.latest ?? ""
                let detail: some SQL::SQL.Query.Expression<Swift.String> = upstream + ": matches " + matches + ", latest " + latest
                return Census.Finding.Record.Columns(rule: rule, package: o.package, detail: detail)
            }
            return SQL.Expression(rows)
        }

        static func frozenLayoutChange(in run: Census.Run.ID) -> Census.Finding.Statement {
            let rule = Census.Rule.frozenLayoutChange.description
            let members = Census.Declaration.Record
                .join(Census.Run.Member.all) { y, m in m.revision.eq(y.revision) && m.run.eq(run.underlying) }
            let revised = members.join(Census.Revision.Record.all) { y, _, r in r.id.eq(y.revision) }
            let laid = revised.join(Census.Declaration.Layout.all) { y, _, r, l in
                let same: some SQL::SQL.Query.Expression<Bool> = l.repository.eq(r.repository) && l.package.eq(y.package)
                let path: some SQL::SQL.Query.Expression<Bool> = l.path.eq(y.path) && l.requirements.eq(y.requirements)
                return same && path
            }
            let changed = laid.where { y, _, _, l in
                let frozen: some SQL::SQL.Query.Expression<Bool> = y.isFrozen && l.isFrozen
                return frozen && l.layout.neq(y.layout)
            }
            let rows = changed.distinct().select { y, _, _, l in
                let condition: some SQL::SQL.Query.Expression<Swift.String> = SQL::SQL.Case<Bool, Swift.String>()
                    .when(y.requirements.eq(""), then: "")
                    .else(" where " + y.requirements)
                let layouts: some SQL::SQL.Query.Expression<Swift.String> = ": frozen as (" + l.layout + "), now (" + y.layout + ")"
                let detail: some SQL::SQL.Query.Expression<Swift.String> = y.path + condition + layouts
                return Census.Finding.Record.Columns(rule: rule, package: y.package, detail: detail)
            }
            return SQL.Expression(rows)
        }

        static func productBoundary(in run: Census.Run.ID) -> Census.Finding.Statement {
            let libraries = Census.Repository.Class.libraries
                .map { stated -> ISO.`9075`.Fragment in "\(bind: stated.description)" }
                .joined(separator: ", ")
            let topLayers = (Census.Repository.Class.downstream + [.house])
                .map { stated -> ISO.`9075`.Fragment in "\(bind: stated.description)" }
                .joined(separator: ", ")
            let aboveStatute = (Census.Repository.Class.downstream + [.house])
                .map { stated -> ISO.`9075`.Fragment in "\(bind: stated.description)" }
                .joined(separator: ", ")
            let rulecodes = [Census.Repository.Class.atom, .standard, .composition, .extensions]
                .map { stated -> ISO.`9075`.Fragment in "\(bind: stated.description)" }
                .joined(separator: ", ")
            let forbiddenSuffixes: [String] = [
                " Store", " Feature", " SwiftUI", " SQL", " Schema", " HTML", " Site", " MCP", " Command",
                " Dependency", " Test Support", " Intents", " App", " Server",
            ]
            let forbiddenCondition =
                forbiddenSuffixes
                .map { suffix(#"e."product""#, $0) }
                .joined(separator: " OR ")
            return #sql(
                """
                WITH "known" AS MATERIALIZED (
                    SELECT LOWER(m."origin") AS "origin", r."repository" AS "repository", r."class" AS "class"
                    FROM \(Census.Revision.Record.self) r
                    JOIN \(Census.Run.Member.self) m ON m."revision" = r."id" AND m."run" = \(bind: run.underlying)
                    WHERE r."class" IS NOT NULL
                    UNION
                    SELECT LOWER(p."owner" || '/' || p."name") AS "origin", p."owner" || '/' || p."name" AS "repository",
                        p."class" AS "class"
                    FROM \(Census.Placement.Record.self) p
                    WHERE p."class" IS NOT NULL
                        AND NOT EXISTS (
                            SELECT 1 FROM \(Census.Run.Member.self) m
                            JOIN \(Census.Revision.Record.self) r ON r."id" = m."revision"
                            WHERE m."run" = \(bind: run.underlying)
                                AND LOWER(m."origin") = LOWER(p."owner" || '/' || p."name")
                                AND r."class" IS NOT NULL
                        )
                ),
                "edges" AS MATERIALIZED (
                    SELECT DISTINCT d."revision" AS "revision", d."package" AS "package",
                        r."class" AS "sourceClass", m."origin" AS "sourceOrigin",
                        d."repository" AS "targetOrigin", k."repository" AS "targetRepository", k."class" AS "targetClass",
                        e."name" AS "product"
                    FROM \(Census.Requirement.Record.self) e
                    JOIN \(Census.Target.Record.self) g
                        ON g."revision" = e."revision" AND g."package" = e."package" AND g."name" = e."target"
                    JOIN \(Census.Dependency.Record.self) d
                        ON d."revision" = e."revision" AND d."package" = e."package" AND d."identity" = LOWER(e."provider")
                    JOIN \(Census.Run.Member.self) m ON m."revision" = d."revision" AND m."run" = \(bind: run.underlying)
                    JOIN \(Census.Revision.Record.self) r ON r."id" = d."revision"
                    JOIN \(Census.Package.Record.self) o
                        ON o."revision" = d."revision" AND o."package" = d."package" AND NOT o."isFixture"
                    JOIN "known" k ON k."origin" = LOWER(d."repository")
                    WHERE e."kind" = \(bind: Census.Requirement.Kind.product.rawValue)
                        AND g."kind" = 'regular' AND NOT \(suffix(#"g."name""#, " Test Support"))
                        AND LOWER(d."repository") <> LOWER(m."origin")
                )
                SELECT DISTINCT \(bind: Census.Rule.productBoundary.rawValue) AS "rule", e."package" AS "package",
                    e."targetRepository" || ' (library depends on ' || e."targetClass" || ')' AS "detail"
                FROM "edges" e
                WHERE e."sourceClass" IN (\(libraries)) AND e."targetClass" IN (\(topLayers))
                UNION
                SELECT DISTINCT \(bind: Census.Rule.productBoundary.rawValue) AS "rule", e."package" AS "package",
                    e."targetRepository" || ' (product depends on ' || e."targetClass" || ')' AS "detail"
                FROM "edges" e
                WHERE e."sourceClass" = \(bind: Census.Repository.Class.product.rawValue)
                    AND e."targetClass" IN (
                        \(bind: Census.Repository.Class.instance.rawValue),
                        \(bind: Census.Repository.Class.host.rawValue),
                        \(bind: Census.Repository.Class.statute.rawValue),
                        \(bind: Census.Repository.Class.statuteComposition.rawValue)
                    )
                UNION
                SELECT DISTINCT \(bind: Census.Rule.productBoundary.rawValue) AS "rule", e."package" AS "package",
                    e."targetRepository" || ' (host depends on host)' AS "detail"
                FROM "edges" e
                WHERE e."sourceClass" = \(bind: Census.Repository.Class.host.rawValue)
                    AND e."targetClass" = \(bind: Census.Repository.Class.host.rawValue)
                UNION
                SELECT DISTINCT \(bind: Census.Rule.productBoundary.rawValue) AS "rule", e."package" AS "package",
                    e."targetRepository" || ' (statute depends on ' || e."targetClass" || ')' AS "detail"
                FROM "edges" e
                WHERE e."sourceClass" = \(bind: Census.Repository.Class.statute.rawValue)
                    AND e."targetClass" IN (\(aboveStatute))
                UNION
                SELECT DISTINCT \(bind: Census.Rule.productBoundary.rawValue) AS "rule", e."package" AS "package",
                    e."targetRepository" || ' (statute depends on a coenttb library)' AS "detail"
                FROM "edges" e
                WHERE e."sourceClass" = \(bind: Census.Repository.Class.statute.rawValue)
                    AND e."targetClass" IN (\(rulecodes))
                    AND LOWER(e."targetOrigin") LIKE 'coenttb/%'
                UNION
                SELECT DISTINCT \(bind: Census.Rule.productBoundary.rawValue) AS "rule", e."package" AS "package",
                    e."targetRepository" || ': ' || e."product" || ' (internal product target)' AS "detail"
                FROM "edges" e
                WHERE e."sourceClass" = \(bind: Census.Repository.Class.product.rawValue)
                    AND e."targetClass" = \(bind: Census.Repository.Class.product.rawValue)
                    AND (\(forbiddenCondition))
                """,
                as: Census.Finding.Record.self
            )
        }

        static func substantial(_ declaration: Census.Declaration.Record.TableColumns) -> some SQL::SQL.Query.Expression<Bool> {
            let macro = Census.Declaration.Kind.macro.rawValue
            let enumeration = Census.Declaration.Kind.enum.rawValue
            let empty: some SQL::SQL.Query.Expression<Bool> = declaration.kind.eq(enumeration) && declaration.cases.eq(0)
            return declaration.kind.neq(macro) && !empty
        }

        static func downstreamDeclared(in run: Census.Run.ID) -> some SQL::SQL.Query.Partial<Downstream> {
            let classes = Census.Repository.Class.downstream.map { Swift.String?.some($0.description) }
            let revised = Census.Declaration.Record
                .join(Census.Revision.Record.all) { y, r in r.id.eq(y.revision) && r.class.in(classes) }
            let members = revised.where { _, r in r.id.in(Census.Run.Member.revisions(in: run)) }
            let packaged = members.join(Census.Package.Record.all) { y, _, o in
                let same: some SQL::SQL.Query.Expression<Bool> = o.revision.eq(y.revision) && o.package.eq(y.package)
                return same && !o.isFixture
            }
            let targeted = packaged.join(Census.Target.Record.all) { y, _, _, g in
                let same: some SQL::SQL.Query.Expression<Bool> = g.revision.eq(y.revision) && g.package.eq(y.package)
                return same && g.name.eq(y.target)
            }
            let kept = targeted.where { y, _, _, g in Census.Target.Record.regular(g) && substantial(y) }
            return kept.distinct().select { y, r, _, _ in
                Downstream.Columns(
                    repository: r.repository,
                    package: y.package,
                    path: y.path,
                    requirements: y.requirements,
                    enclosing: y.enclosing
                )
            }
        }

        static func duplicateDownstream(in run: Census.Run.ID) -> Census.Finding.Statement {
            let rule = Census.Rule.duplicateDownstream.rawValue
            let macro = Census.Declaration.Kind.macro.rawValue
            let enumeration = Census.Declaration.Kind.enum.rawValue
            let parallel =
                Downstream
                .where { d in d.enclosing.neq("") }
                .group { d in (d.repository, d.path, d.requirements) }
                .select { d in
                    let package: some SQL::SQL.Query.Expression<Swift.String> = d.package.min() ?? ""
                    return Parallel.Columns(repository: d.repository, package: package, path: d.path, requirements: d.requirements)
                }
            let spread =
                Parallel
                .group { p in (p.path, p.requirements) }
                .select { p in Spread.Columns(path: p.path, requirements: p.requirements, repositories: p.repository.count()) }
            let libraries = Downstream.join(Own.all) { d, l in d.path.eq(l.path) && d.requirements.eq(l.requirements) }
            let unmacroed = libraries.where { _, l in l.kind.neq(macro) }
            let substantive = unmacroed.where { _, l in !(l.kind.eq(enumeration) && l.cases.eq(0)) }
            let declaredInLibrary = substantive.distinct().select { d, l in
                let path: some SQL::SQL.Query.Expression<Swift.String> = SQL::SQL.Case<Bool, Swift.String>()
                    .when(d.requirements.eq(""), then: d.path)
                    .else(d.path + " where " + d.requirements)
                let detail: some SQL::SQL.Query.Expression<Swift.String> = path + " (declared in " + l.package + ")"
                return Census.Finding.Record.Columns(rule: rule, package: d.package, detail: detail)
            }
            let spreading = Parallel.join(Spread.all) { p, c in p.path.eq(c.path) && p.requirements.eq(c.requirements) }
            let declaredInParallel = spreading.where { _, c in c.repositories.gt(1) }.distinct().select { p, _ in
                let path: some SQL::SQL.Query.Expression<Swift.String> = SQL::SQL.Case<Bool, Swift.String>()
                    .when(p.requirements.eq(""), then: p.path)
                    .else(p.path + " where " + p.requirements)
                return Census.Finding.Record.Columns(rule: rule, package: p.package, detail: path)
            }
            return SQL.Expression(
                SQL::SQL.With {
                    Own.statement(in: run).materialized()
                    downstreamDeclared(in: run).materialized()
                    parallel
                    spread
                } query: {
                    declaredInLibrary.union(declaredInParallel)
                }
            )
        }
    }
#endif
