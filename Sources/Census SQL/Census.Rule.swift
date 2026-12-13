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
            #sql(
                """
                WITH \(placed(in: run)), \(own),
                "declared" AS (
                    SELECT DISTINCT y."package" AS "package", y."path" AS "path", y."requirements" AS "requirements",
                        CASE WHEN y."claimed" THEN 1 ELSE 0 END AS "claimed"
                    FROM "own" y
                    WHERE y."kind" <> \(bind: Census.Declaration.Kind.macro.rawValue) AND y."enclosing" <> ''
                ),
                "counted" AS (
                    SELECT "package", "path", "requirements", "claimed",
                        COUNT(*) OVER (PARTITION BY "path", "requirements") AS "packages",
                        SUM("claimed") OVER (PARTITION BY "path", "requirements") AS "claimants"
                    FROM "declared"
                )
                SELECT \(bind: Census.Rule.duplicatePath.rawValue) AS "rule", c."package" AS "package",
                    CASE WHEN c."requirements" = '' THEN c."path" ELSE c."path" || ' where ' || c."requirements" END AS "detail"
                FROM "counted" c
                WHERE c."packages" > 1 AND (c."claimed" = 0 OR c."claimants" > 1)
                """,
                as: Census.Finding.Record.self
            )
        }

        static func gluePackage(in run: Census.Run.ID) -> Census.Finding.Statement {
            #sql(
                """
                WITH \(placed(in: run)), \(own), \(glue)
                SELECT \(bind: Census.Rule.gluePackage.rawValue) AS "rule", u."package" AS "package", r."concept" AS "detail"
                FROM "glue" u
                JOIN "placed" r ON r."id" = u."revision"
                """,
                as: Census.Finding.Record.self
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

        static func classPlacement(in run: Census.Run.ID) -> Census.Finding.Statement {
            let frameworks = Census.Import.frameworks.sorted()
                .map { name -> ISO.`9075`.Fragment in "\(bind: name)" }
                .joined(separator: ", ")
            return #sql(
                """
                WITH \(placed(in: run)), \(takes),
                "high" AS MATERIALIZED (
                    SELECT DISTINCT e."source" AS "revision", e."package" AS "package"
                    FROM "takes" e
                    JOIN "placed" t ON t."id" = e."target"
                    WHERE t."class" <> \(bind: Census.Repository.Class.atom.rawValue)
                ),
                "external" AS MATERIALIZED (
                    SELECT DISTINCT e."revision" AS "revision", e."package" AS "package"
                    FROM \(Census.Requirement.Record.self) e
                    JOIN "placed" r ON r."id" = e."revision" AND r."class" = \(bind: Census.Repository.Class.composition.rawValue)
                    JOIN \(Census.Target.Record.self) g
                        ON g."revision" = e."revision" AND g."package" = e."package" AND g."name" = e."target"
                    JOIN \(Census.Dependency.Record.self) d
                        ON d."revision" = e."revision" AND d."package" = e."package" AND d."identity" = LOWER(e."provider")
                    LEFT JOIN "placed" t ON t."origin" = d."repository"
                    WHERE e."kind" = \(bind: Census.Requirement.Kind.product.rawValue)
                        AND g."kind" = 'regular' AND NOT \(suffix(#"g."name""#, " Test Support"))
                        AND d."repository" IS NOT NULL
                        AND t."id" IS NULL
                ),
                "primaryTarget" AS MATERIALIZED (
                    SELECT DISTINCT c."revision" AS "revision", c."package" AS "package"
                    FROM \(Census.Target.Record.self) c
                    JOIN "placed" r ON r."id" = c."revision" AND r."class" = \(bind: Census.Repository.Class.composition.rawValue)
                    WHERE \(shipped("c")) AND c."concept" = r."concept"
                ),
                "framework" AS MATERIALIZED (
                    SELECT DISTINCT i."revision" AS "revision", i."package" AS "package"
                    FROM \(Census.Import.Record.self) i
                    JOIN "placed" r ON r."id" = i."revision" AND r."class" = \(bind: Census.Repository.Class.composition.rawValue)
                    JOIN \(Census.Target.Record.self) g
                        ON g."revision" = i."revision" AND g."package" = i."package" AND g."name" = i."target"
                    LEFT JOIN "primaryTarget" pt ON pt."revision" = i."revision" AND pt."package" = i."package"
                    WHERE \(shipped("g"))
                        AND i."module" IN (\(frameworks))
                        AND (g."concept" = r."concept" OR pt."package" IS NULL)
                        AND NOT EXISTS (
                            SELECT 1 FROM \(Census.Requirement.Record.self) e
                            WHERE e."revision" = i."revision" AND e."package" = i."package" AND e."target" = i."target"
                                AND REPLACE(e."name", ' ', '_') = i."module"
                        )
                )
                SELECT \(bind: Census.Rule.classPlacement.rawValue) AS "rule", o."package" AS "package",
                    \(bind: Census.Repository.Class.atom.rawValue) AS "detail"
                FROM \(Census.Package.Record.self) o
                JOIN "placed" r ON r."id" = o."revision"
                LEFT JOIN "high" h ON h."revision" = o."revision" AND h."package" = o."package"
                LEFT JOIN "external" x ON x."revision" = o."revision" AND x."package" = o."package"
                LEFT JOIN "framework" fw ON fw."revision" = o."revision" AND fw."package" = o."package"
                WHERE NOT o."isNested" AND r."class" = \(bind: Census.Repository.Class.composition.rawValue)
                    AND h."package" IS NULL AND x."package" IS NULL AND fw."package" IS NULL
                    AND EXISTS (
                        SELECT 1 FROM \(Census.Target.Record.self) g
                        WHERE g."revision" = o."revision" AND g."package" = o."package" AND \(shipped("g"))
                    )
                """,
                as: Census.Finding.Record.self
            )
        }

        static func privateDependency(in run: Census.Run.ID) -> Census.Finding.Statement {
            #sql(
                """
                SELECT DISTINCT \(bind: Census.Rule.privateDependency.rawValue) AS "rule", d."package" AS "package",
                    d."repository" AS "detail"
                FROM \(Census.Dependency.Record.self) d
                JOIN \(Census.Run.Member.self) m ON m."revision" = d."revision" AND m."run" = \(bind: run.underlying)
                JOIN \(Census.Package.Record.self) o
                    ON o."revision" = d."revision" AND o."package" = d."package" AND NOT o."isFixture"
                JOIN \(Census.Placement.Record.self) s
                    ON s."owner" || '/' || LOWER(s."name") = m."origin"
                    AND s."visibility" = \(bind: GitHub.Repository.Visibility.public.rawValue)
                JOIN \(Census.Placement.Record.self) t
                    ON t."owner" || '/' || LOWER(t."name") = d."repository"
                    AND t."visibility" <> \(bind: GitHub.Repository.Visibility.public.rawValue)
                """,
                as: Census.Finding.Record.self
            )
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
            #sql(
                """
                SELECT DISTINCT \(bind: Census.Rule.upstreamFork.rawValue) AS "rule", d."package" AS "package",
                    d."repository" || ' -> ' || f."owner" || '/' || f."name" AS "detail"
                FROM \(Census.Dependency.Record.self) d
                JOIN \(Census.Run.Member.self) m ON m."revision" = d."revision" AND m."run" = \(bind: run.underlying)
                JOIN \(Census.Revision.Record.self) r ON r."id" = d."revision"
                JOIN \(Census.Package.Record.self) o
                    ON o."revision" = d."revision" AND o."package" = d."package" AND NOT o."isFixture"
                JOIN \(Census.Placement.Record.self) f
                    ON f."class" = \(bind: Census.Repository.Class.fork.rawValue)
                    AND NOT f."archived"
                    AND f."upstream" IS NOT NULL
                    AND REPLACE(LOWER(f."upstream"), '.git', '') = 'https://github.com/' || d."repository"
                WHERE d."repository" IS NOT NULL
                    AND (r."class" IS NULL OR r."class" <> \(bind: Census.Repository.Class.fork.rawValue))
                UNION
                SELECT DISTINCT \(bind: Census.Rule.upstreamFork.rawValue) AS "rule", d."package" AS "package",
                    f."owner" || '/' || f."name" || ' (the fork itself)' AS "detail"
                FROM \(Census.Dependency.Record.self) d
                JOIN \(Census.Run.Member.self) m ON m."revision" = d."revision" AND m."run" = \(bind: run.underlying)
                JOIN \(Census.Revision.Record.self) r ON r."id" = d."revision"
                JOIN \(Census.Package.Record.self) o
                    ON o."revision" = d."revision" AND o."package" = d."package" AND NOT o."isFixture"
                JOIN \(Census.Placement.Record.self) f
                    ON f."class" = \(bind: Census.Repository.Class.fork.rawValue)
                    AND NOT f."archived"
                    AND LOWER(f."owner" || '/' || f."name") = LOWER(d."repository")
                WHERE d."repository" IS NOT NULL
                    AND (r."class" IS NULL OR r."class" <> \(bind: Census.Repository.Class.fork.rawValue))
                """,
                as: Census.Finding.Record.self
            )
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

        static func duplicateDownstream(in run: Census.Run.ID) -> Census.Finding.Statement {
            #sql(
                """
                WITH \(placed(in: run)), \(own), \(downstream(in: run)),
                "downstreamDeclared" AS MATERIALIZED (
                    SELECT DISTINCT d."repository" AS "repository", y."package" AS "package", y."path" AS "path",
                        y."requirements" AS "requirements", y."enclosing" AS "enclosing"
                    FROM \(Census.Declaration.Record.self) y
                    JOIN "downstream" d ON d."id" = y."revision"
                    JOIN \(Census.Package.Record.self) o
                        ON o."revision" = y."revision" AND o."package" = y."package" AND NOT o."isFixture"
                    JOIN \(Census.Target.Record.self) g
                        ON g."revision" = y."revision" AND g."package" = y."package" AND g."name" = y."target"
                    WHERE g."kind" = 'regular' AND NOT \(suffix(#"g."name""#, " Test Support"))
                        AND y."kind" <> \(bind: Census.Declaration.Kind.macro.rawValue)
                        AND NOT (y."kind" = \(bind: Census.Declaration.Kind.enum.rawValue) AND y."cases" = 0)
                ),
                "libraryDeclared" AS MATERIALIZED (
                    SELECT DISTINCT y."package" AS "package", y."path" AS "path", y."requirements" AS "requirements"
                    FROM "own" y
                    WHERE y."kind" <> \(bind: Census.Declaration.Kind.macro.rawValue)
                        AND NOT (y."kind" = \(bind: Census.Declaration.Kind.enum.rawValue) AND y."cases" = 0)
                ),
                "parallelDownstream" AS (
                    SELECT "repository", "package", "path", "requirements",
                        COUNT(*) OVER (PARTITION BY "path", "requirements") AS "repositories"
                    FROM (
                        SELECT DISTINCT "repository", MIN("package") AS "package", "path", "requirements"
                        FROM "downstreamDeclared"
                        WHERE "enclosing" <> ''
                        GROUP BY "repository", "path", "requirements"
                    ) "perRepo"
                )
                SELECT DISTINCT \(bind: Census.Rule.duplicateDownstream.rawValue) AS "rule", d."package" AS "package",
                    (CASE WHEN d."requirements" = '' THEN d."path" ELSE d."path" || ' where ' || d."requirements" END)
                        || ' (declared in ' || l."package" || ')' AS "detail"
                FROM "downstreamDeclared" d
                JOIN "libraryDeclared" l ON l."path" = d."path" AND l."requirements" = d."requirements"
                UNION
                SELECT DISTINCT \(bind: Census.Rule.duplicateDownstream.rawValue) AS "rule", p."package" AS "package",
                    CASE WHEN p."requirements" = '' THEN p."path" ELSE p."path" || ' where ' || p."requirements" END AS "detail"
                FROM "parallelDownstream" p
                WHERE p."repositories" > 1
                """,
                as: Census.Finding.Record.self
            )
        }
    }
#endif
