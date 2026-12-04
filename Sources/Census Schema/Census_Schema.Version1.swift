#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        /// Version 1: revisions, runs and their members, and every fact of a revision of a revision.
        enum Version1 {}
    }

    extension Census_Schema.Version1 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE TABLE "repositoryRevisions" (
                        "id" INTEGER PRIMARY KEY,
                        "repository" TEXT NOT NULL,
                        "layer" TEXT,
                        "class" TEXT,
                        "destination" TEXT,
                        "unread" TEXT,
                        "concept" TEXT NOT NULL,
                        "head" TEXT NOT NULL,
                        "reader" INTEGER NOT NULL,
                        "dirty" BOOLEAN NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE UNIQUE INDEX "repositoryRevisionsClean" ON "repositoryRevisions" ("repository", "head", "reader")
                    WHERE NOT "dirty"
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "runs" (
                        "id" INTEGER PRIMARY KEY,
                        "name" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "runMembers" (
                        "run" INTEGER NOT NULL REFERENCES "runs"("id") ON DELETE CASCADE,
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id"),
                        "origin" TEXT,
                        "organization" TEXT NOT NULL,
                        PRIMARY KEY ("run", "revision")
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "runMembersRevision" ON "runMembers" ("revision", "run")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "packages" (
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id") ON DELETE CASCADE,
                        "package" TEXT NOT NULL,
                        "name" TEXT NOT NULL,
                        "isNested" BOOLEAN NOT NULL,
                        "isFixture" BOOLEAN NOT NULL,
                        "tools" TEXT NOT NULL,
                        PRIMARY KEY ("revision", "package")
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "packageDependencies" (
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id") ON DELETE CASCADE,
                        "package" TEXT NOT NULL,
                        "identity" TEXT NOT NULL,
                        "kind" TEXT NOT NULL,
                        "location" TEXT NOT NULL,
                        "requirement" TEXT NOT NULL,
                        "traits" TEXT NOT NULL,
                        "repository" TEXT
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE UNIQUE INDEX "packageDependenciesKey" ON "packageDependencies" ("revision", "package", "identity")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "packageDependenciesRepository" ON "packageDependencies" ("repository")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "products" (
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id") ON DELETE CASCADE,
                        "package" TEXT NOT NULL,
                        "name" TEXT NOT NULL,
                        "kind" TEXT NOT NULL,
                        "library" TEXT,
                        "targets" TEXT NOT NULL,
                        "concept" TEXT NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE UNIQUE INDEX "productsKey" ON "products" ("revision", "package", "name")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "targets" (
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id") ON DELETE CASCADE,
                        "package" TEXT NOT NULL,
                        "name" TEXT NOT NULL,
                        "kind" TEXT NOT NULL,
                        "path" TEXT,
                        "files" INTEGER NOT NULL,
                        "lines" INTEGER NOT NULL,
                        "concept" TEXT NOT NULL,
                        "exposed" BOOLEAN NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE UNIQUE INDEX "targetsKey" ON "targets" ("revision", "package", "name")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "declarations" (
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id") ON DELETE CASCADE,
                        "package" TEXT NOT NULL,
                        "target" TEXT NOT NULL,
                        "path" TEXT NOT NULL,
                        "name" TEXT NOT NULL,
                        "kind" TEXT NOT NULL,
                        "access" TEXT NOT NULL,
                        "generics" TEXT NOT NULL,
                        "associated" TEXT NOT NULL,
                        "cases" INTEGER,
                        "stored" INTEGER NOT NULL,
                        "inherits" TEXT NOT NULL,
                        "aliased" TEXT NOT NULL,
                        "isInExtension" BOOLEAN NOT NULL,
                        "requirements" TEXT NOT NULL,
                        "module" TEXT NOT NULL,
                        "condition" TEXT NOT NULL,
                        "file" TEXT NOT NULL,
                        "line" INTEGER NOT NULL,
                        "concept" TEXT NOT NULL,
                        "enclosing" TEXT NOT NULL,
                        "claimed" BOOLEAN NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "declarationsTarget"
                    ON "declarations" ("revision", "package", "target", "access", "kind", "path")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "declarationsConcept" ON "declarations" ("revision", "concept")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "packageTraits" (
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id") ON DELETE CASCADE,
                        "package" TEXT NOT NULL,
                        "name" TEXT NOT NULL,
                        "enables" TEXT NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE UNIQUE INDEX "packageTraitsKey" ON "packageTraits" ("revision", "package", "name")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "targetDependencies" (
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id") ON DELETE CASCADE,
                        "package" TEXT NOT NULL,
                        "target" TEXT NOT NULL,
                        "kind" TEXT NOT NULL,
                        "name" TEXT NOT NULL,
                        "provider" TEXT,
                        "platforms" TEXT NOT NULL,
                        "traits" TEXT NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "targetDependenciesPackage" ON "targetDependencies" ("revision", "package", "target")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "imports" (
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id") ON DELETE CASCADE,
                        "package" TEXT NOT NULL,
                        "target" TEXT NOT NULL,
                        "module" TEXT NOT NULL,
                        "access" TEXT,
                        "isExported" BOOLEAN NOT NULL,
                        "attributes" TEXT NOT NULL,
                        "condition" TEXT NOT NULL,
                        "files" INTEGER NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "importsPackage" ON "imports" ("revision", "package", "target")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "extensions" (
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id") ON DELETE CASCADE,
                        "package" TEXT NOT NULL,
                        "target" TEXT NOT NULL,
                        "extended" TEXT NOT NULL,
                        "module" TEXT NOT NULL,
                        "conformances" TEXT NOT NULL,
                        "requirements" TEXT NOT NULL,
                        "surface" INTEGER NOT NULL,
                        "nested" INTEGER NOT NULL,
                        "condition" TEXT NOT NULL,
                        "file" TEXT NOT NULL,
                        "line" INTEGER NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "extensionsPackage" ON "extensions" ("revision", "package", "target")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "members" (
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id") ON DELETE CASCADE,
                        "package" TEXT NOT NULL,
                        "target" TEXT NOT NULL,
                        "owner" TEXT NOT NULL,
                        "isInExtension" BOOLEAN NOT NULL,
                        "kind" TEXT NOT NULL,
                        "name" TEXT NOT NULL,
                        "access" TEXT NOT NULL,
                        "isStatic" BOOLEAN NOT NULL,
                        "isMutating" BOOLEAN NOT NULL,
                        "isAsync" BOOLEAN NOT NULL,
                        "thrown" TEXT NOT NULL,
                        "generics" TEXT NOT NULL,
                        "arity" INTEGER NOT NULL,
                        "parameters" TEXT NOT NULL,
                        "names" TEXT NOT NULL,
                        "defaults" TEXT NOT NULL,
                        "result" TEXT NOT NULL,
                        "isStored" BOOLEAN NOT NULL,
                        "condition" TEXT NOT NULL,
                        "file" TEXT NOT NULL,
                        "line" INTEGER NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "membersPackage" ON "members" ("revision", "package", "target")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "memberUses" (
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id") ON DELETE CASCADE,
                        "package" TEXT NOT NULL,
                        "target" TEXT NOT NULL,
                        "name" TEXT NOT NULL,
                        "count" INTEGER NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "memberUsesPackage" ON "memberUses" ("revision", "package", "target")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "typeReferences" (
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id") ON DELETE CASCADE,
                        "package" TEXT NOT NULL,
                        "target" TEXT NOT NULL,
                        "from" TEXT NOT NULL,
                        "member" TEXT NOT NULL,
                        "written" TEXT NOT NULL,
                        "position" TEXT NOT NULL,
                        "isGeneric" BOOLEAN NOT NULL,
                        "count" INTEGER NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "typeReferencesPackage" ON "typeReferences" ("revision", "package", "target")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "failures" (
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id") ON DELETE CASCADE,
                        "package" TEXT NOT NULL,
                        "reason" TEXT NOT NULL,
                        "isFixture" BOOLEAN NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "failuresPackage" ON "failures" ("revision", "package")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "governed" (
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id") ON DELETE CASCADE,
                        "place" INTEGER NOT NULL,
                        "organization" TEXT NOT NULL,
                        PRIMARY KEY ("revision", "place")
                    )
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
