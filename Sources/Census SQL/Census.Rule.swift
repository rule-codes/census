#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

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
            case .layerDirection: layerDirection(in: run)
            case .packageCycle, .kindPackage, .unnamedTrait, .unneededTrait: nil
            case .duplicatePath: duplicatePath(in: run)
            case .gluePackage: gluePackage(in: run)
            case .unreadManifest: unreadManifest(in: run)
            case .layerPlacement: layerPlacement(in: run)
            }
        }

        /// The run's revisions that a layer places, as two common table expressions, without the `WITH`.
        ///
        /// `layers` is the layer each organization states: the one its own `.github` repository's revision in the run
        /// states. `placed` is every revision of the run that is a library with one of the four layers, with its class.
        /// A library's layer is the one its own revision states; when it states none, a repository that states `library`,
        /// `extensions` or no class has
        /// its organization's layer, and one that states `pre-institute` has its destination's. A repository of any other
        /// class, one whose metadata could not be read, and one that states a layer outside the four, is placed nowhere:
        /// it is stored, and no rule judges it or a dependency on it. A layer is so derived per run and stored on no
        /// package: it is a fact of the revision that states it, so a run that read an earlier revision keeps its
        /// answer, and a run that read no statement for a repository does not place it.
        static func placed(in run: Census.Run.ID) -> ISO.`9075`.Fragment {
            let libraries = [Census.Repository.Word.library, .preInstitute, .extensions]
                .map { name -> ISO.`9075`.Fragment in "\(bind: name.description)" }
                .joined(separator: ", ")
            let four = Census.Layer.ascending.map { layer -> ISO.`9075`.Fragment in "\(bind: layer.rawValue)" }.joined(separator: ", ")
            return """
                "layers" AS (
                    SELECT m."organization" AS "organization", MIN(g."layer") AS "layer"
                    FROM \(Census.Revision.Record.self) g
                    JOIN \(Census.Run.Member.self) m ON m."revision" = g."id" AND m."run" = \(bind: run.underlying)
                    WHERE g."layer" IN (\(four)) AND m."origin" = m."organization" || '/.github'
                    GROUP BY m."organization"
                ),
                "placed" AS (
                    SELECT r."id" AS "id", m."origin" AS "origin", r."repository" AS "repository", r."concept" AS "concept",
                        COALESCE(r."layer", l."layer") AS "layer", r."class" AS "class"
                    FROM \(Census.Revision.Record.self) r
                    JOIN \(Census.Run.Member.self) m ON m."revision" = r."id" AND m."run" = \(bind: run.underlying)
                    LEFT JOIN "layers" l ON l."organization" = CASE
                        WHEN r."class" = \(bind: Census.Repository.Word.preInstitute.rawValue) THEN LOWER(r."destination")
                        ELSE m."organization"
                    END
                    WHERE r."unread" IS NULL AND (r."class" IS NULL OR r."class" IN (\(libraries)))
                        AND COALESCE(r."layer", l."layer") IN (\(four))
                )
                """
        }

        /// Whether the placed library aliased `alias` states a class other than `extensions`.
        static func unextended(_ alias: String) -> ISO.`9075`.Fragment {
            """
            (\(raw: alias)."class" IS NULL OR \(raw: alias)."class" <> \(bind: Census.Repository.Word.extensions.rawValue))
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

        /// A layer's rank as SQL, from the layer column of the table aliased `alias`: ``Census/Layer/rank``, so atoms and
        /// molecules are one layer.
        static func rank(_ alias: String) -> ISO.`9075`.Fragment {
            let cases =
                Census.Layer.ascending
                .compactMap { layer -> ISO.`9075`.Fragment? in
                    layer.rank.map { rank in "WHEN \(bind: layer.rawValue) THEN \(bind: rank)" }
                }
                .joined(separator: " ")
            return "CASE \(raw: alias).\(quote: "layer") \(cases) END"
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

        /// A package takes a library in a higher layer, by ``takes``, gated or not.
        static func layerDirection(in run: Census.Run.ID) -> Census.Finding.Statement {
            #sql(
                """
                WITH \(placed(in: run)), \(takes)
                SELECT DISTINCT \(bind: Census.Rule.layerDirection.rawValue) AS "rule", e."package" AS "package",
                    e."identity" AS "detail"
                FROM "takes" e
                JOIN "placed" r ON r."id" = e."source"
                JOIN "placed" t ON t."id" = e."target"
                WHERE \(rank("r")) < \(rank("t"))
                """,
                as: Census.Finding.Record.self
            )
        }

        /// A key is a nested path with the requirements of the extension that declares it; a top-level type's owner is
        /// `institute lint`'s `top level type owner`. The packages that declare a key and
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

        /// A composition placed too high: the root package of a library in the compositions layer that ships a target and
        /// needs nothing above the atoms. It needs a higher layer when it takes, by ``takes``, a library of the standards
        /// or the compositions. It needs a package outside the fleet when a regular target of it that is not
        /// `… Test Support` takes a product of a dependency that names a repository and is no placed library; what only a
        /// macro target takes, as swift-syntax, is no such need, and a path or registry dependency names no repository. It
        /// needs a platform framework when a target ``shipped(_:)`` names imports one of
        /// ``Census/Import/frameworks`` that is no module the target takes as a dependency (the fleet's own `Kernel`
        /// shares its name with a framework), unless the package has a primary target, one with the concept its repository's
        /// name claims, and the import is in another target: that target is platform glue beside a model that needs no
        /// platform, and glue is a target at whatever layer its package sits. A library of class `extensions` stays at the
        /// layer it states, and is not asked. The detail is the layer it can sit in. The
        /// packages that take a higher layer are found once, in `high`, which is materialized, and joined away. Asked
        /// per composition inside a `NOT EXISTS`, or joined without `MATERIALIZED`, PostgreSQL 16 built ``takes`` again
        /// for every composition: 298 s over a fleet of 771 packages, against 20 s.
        static func layerPlacement(in run: Census.Run.ID) -> Census.Finding.Statement {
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
                    WHERE \(rank("t")) > 0
                )
                SELECT \(bind: Census.Rule.layerPlacement.rawValue) AS "rule", o."package" AS "package",
                    \(bind: Census.Layer.atoms.rawValue) AS "detail"
                FROM \(Census.Package.Record.self) o
                JOIN "placed" r ON r."id" = o."revision"
                LEFT JOIN "high" h ON h."revision" = o."revision" AND h."package" = o."package"
                WHERE NOT o."isNested" AND r."layer" = \(bind: Census.Layer.compositions.rawValue) AND h."package" IS NULL
                    AND \(unextended("r"))
                    AND EXISTS (
                        SELECT 1 FROM \(Census.Target.Record.self) g
                        WHERE g."revision" = o."revision" AND g."package" = o."package" AND \(shipped("g"))
                    )
                    AND NOT EXISTS (
                        SELECT 1 FROM \(Census.Requirement.Record.self) e
                        JOIN \(Census.Target.Record.self) g
                            ON g."revision" = e."revision" AND g."package" = e."package" AND g."name" = e."target"
                        JOIN \(Census.Dependency.Record.self) d
                            ON d."revision" = e."revision" AND d."package" = e."package" AND d."identity" = LOWER(e."provider")
                        WHERE e."revision" = o."revision" AND e."package" = o."package"
                            AND e."kind" = \(bind: Census.Requirement.Kind.product.rawValue)
                            AND g."kind" = 'regular' AND NOT \(suffix(#"g."name""#, " Test Support"))
                            AND d."repository" IS NOT NULL
                            AND NOT EXISTS (SELECT 1 FROM "placed" t WHERE t."origin" = d."repository")
                    )
                    AND NOT EXISTS (
                        SELECT 1 FROM \(Census.Import.Record.self) i
                        JOIN \(Census.Target.Record.self) g
                            ON g."revision" = i."revision" AND g."package" = i."package" AND g."name" = i."target"
                        WHERE i."revision" = o."revision" AND i."package" = o."package" AND \(shipped("g"))
                            AND i."module" IN (\(frameworks))
                            AND NOT EXISTS (
                                SELECT 1 FROM \(Census.Requirement.Record.self) e
                                WHERE e."revision" = i."revision" AND e."package" = i."package" AND e."target" = i."target"
                                    AND REPLACE(e."name", ' ', '_') = i."module"
                            )
                            AND (
                                g."concept" = r."concept"
                                OR NOT EXISTS (
                                    SELECT 1 FROM \(Census.Target.Record.self) c
                                    WHERE c."revision" = o."revision" AND c."package" = o."package" AND \(shipped("c"))
                                        AND c."concept" = r."concept"
                                )
                            )
                    )
                """,
                as: Census.Finding.Record.self
            )
        }
    }
#endif
