#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged
    import GitHub

    extension Census.Rule {
        /// The one query that answers `rule` over the revisions `run` read: a row per finding, in no order; none for a
        /// rule that ``Census/Graph`` answers from the rows of ``Census/Graph/nodes(of:)``,
        /// ``Census/Graph/edges(of:)`` and ``Census/Graph/candidates(of:)``. A text `ORDER BY` follows the database's
        /// collation, which differs between engines and between two installs of one engine, so the order is
        /// ``Census/Rule/ordered(_:)``'s, made after the rows are read.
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
            }
        }

        /// The run's libraries, as a common table expression without the `WITH`: `placed` is every revision of the run
        /// whose class, as census's inventory holds it, is one of ``Census/Repository/Class/libraries``. A repository
        /// of any other class, and one the inventory states no class of, is placed nowhere: it is stored, and no rule
        /// judges it or a dependency on it. The class is the inventory's today, so an earlier run is asked with it too.
        static func placed(in run: Census.Run.ID) -> ISO.`9075`.Fragment {
            let libraries = Census.Repository.Class.libraries
                .map { stated -> ISO.`9075`.Fragment in "\(bind: stated.rawValue)" }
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

        /// Whether the placed library aliased `alias` states a class other than `extensions`.
        static func unextended(_ alias: String) -> ISO.`9075`.Fragment {
            """
            \(raw: alias)."class" <> \(bind: Census.Repository.Class.extensions.rawValue)
            """
        }

        /// The join that keeps the rows of `alias` that belong to a root package. The naming rules ask these alone: a
        /// nested package is an example or a benchmark, and claims no name.
        static func rooted(_ alias: String) -> ISO.`9075`.Fragment {
            """
            JOIN \(Census.Package.Record.self) o
                ON o."revision" = \(raw: alias)."revision" AND o."package" = \(raw: alias)."package" AND NOT o."isNested"
            """
        }

        /// The targets whose declarations are a library's: regular, shipped by a library product, and not
        /// `… Test Support`. The condition over the target row aliased `alias`.
        static func shipped(_ alias: String) -> ISO.`9075`.Fragment {
            """
            \(raw: alias)."kind" = 'regular' AND \(raw: alias)."exposed" AND NOT \(suffix("\(alias).\"name\"", " Test Support"))
            """
        }

        /// Whether the text in `column` ends in `suffix`, compared byte for byte. `LIKE` is no such test: SQLite's
        /// ignores the case of ASCII letters and PostgreSQL's does not. A start below 1 is read apart by the two engines,
        /// so the length is tested first.
        static func suffix(_ column: String, _ suffix: String) -> ISO.`9075`.Fragment {
            // swift-linter:disable:next string utf8 scanning
            // REASON: SQL LENGTH counts characters, not bytes, so the suffix is counted the same way.
            let length = suffix.unicodeScalars.count
            return """
                (LENGTH(\(raw: column)) >= \(raw: "\(length)") AND SUBSTR(\(raw: column), LENGTH(\(raw: column)) - \(raw: "\(length - 1)")) = \(bind: suffix))
                """
        }

        /// Every edge of the run, as a common table expression after ``placed(in:)``: a package of a placed library,
        /// root or nested and never a test fixture, takes the placed library `target`, of another repository, when one of
        /// its regular targets that is not `… Test Support` takes a product of a dependency whose `repository` is that
        /// library's origin. `ungated` is 1 when one such target dependency names no trait condition, and 0 when every
        /// one does. A dependency that only tests take, or that no target takes, is no edge.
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

        /// What a library's root package declares, each once, as a common table expression after ``placed(in:)``: its
        /// public types, typealiases and macros in the targets ``shipped(_:)`` names. The store keeps public declarations
        /// alone.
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

        /// The glue packages, as a common table expression after ``placed(in:)`` and ``own``: a library's root package
        /// that declares a public member in a target ``shipped(_:)`` names, and no public type, typealias or macro but
        /// enums without cases. A library of class `extensions` is glue by design, and is none.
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

        /// A key is a nested path with the requirements of the extension that declares it; a top-level type's owner is
        /// `rule codes lint`'s `top level type owner`. The packages that declare a key and
        /// those of them that claim it are counted in one pass, by two windows. Asked as
        /// `"path" IN (… GROUP BY "path" HAVING COUNT(*) > 1)`, PostgreSQL 16 grouped the declared paths again for every
        /// declared path: 5.4 s over a fleet of 775 packages, against 0.06 s by a window.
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

        /// Every glue package, ``glue``, with the concept its repository's name claims.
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

        /// A manifest of a placed library that did not evaluate, outside a test fixture.
        static func unreadManifest(in run: Census.Run.ID) -> Census.Finding.Statement {
            #sql(
                """
                WITH \(placed(in: run))
                SELECT \(bind: Census.Rule.unreadManifest.rawValue) AS "rule", f."package" AS "package", f."reason" AS "detail"
                FROM \(Census.Failure.Record.self) f
                JOIN "placed" r ON r."id" = f."revision"
                WHERE NOT f."isFixture"
                """,
                as: Census.Finding.Record.self
            )
        }

        /// A composition that could be an atom: the root package of a library of class `composition` that ships a
        /// target and needs nothing beyond the atoms. It needs more when it takes, by ``takes``, gated or not, a library
        /// of another class than `atom`. It needs a package outside the fleet when a regular target of it that is not
        /// `… Test Support` takes a product of a dependency that names a repository and is no placed library; what only a
        /// macro target takes, as swift-syntax, is no such need, and a path or registry dependency names no repository. It
        /// needs a platform framework when a target ``shipped(_:)`` names imports one of
        /// ``Census/Import/frameworks`` that is no module the target takes as a dependency (the fleet's own `Kernel`
        /// shares its name with a framework), unless the package has a primary target, one with the concept its repository's
        /// name claims, and the import is in another target: that target is platform glue beside a model that needs no
        /// platform. The detail is the class it can have. The packages that take more than atoms are found once, in
        /// `high`, which is materialized, and joined away. Asked per composition inside a `NOT EXISTS`, or joined without
        /// `MATERIALIZED`, PostgreSQL 16 built ``takes`` again for every composition: 298 s over a fleet of 771
        /// packages, against 20 s.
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

        /// A package of a public repository the run read, root or nested and never a test fixture, that declares a
        /// dependency on a repository the placements hold as not public: private or internal. Every declared
        /// dependency counts, one that only tests take too: a clone of the package cannot resolve it. A repository is
        /// public or not as the latest `census place` listed it; one it did not list is neither, and is not asked. The
        /// detail is the dependency's repository.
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
    }
#endif
