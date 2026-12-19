#if Store
    import Cardinal
    public import Census
    public import Census_Rules
    import Census_SQL
    import Git
    import GitHub
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Writing: Sendable {
            public let reading: Census.Run.Reading
            public let existing: Census.Run.ID?

            public init(_ reading: Census.Run.Reading, into existing: Census.Run.ID?) {
                self.reading = reading
                self.existing = existing
            }
        }
    }

    extension Census.Query.Writing: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            try Census.Query.Proceeding().run(connection)
            let run: Census.Run
            if let existing {
                run = Census.Run(id: existing, name: reading.name, at: reading.at)
            } else {
                let lastRun = try Census.Run.Record.latest.fetch.one(connection).flatMap { $0 }
                run = Census.Run(id: .init((lastRun ?? 0) + 1), name: reading.name, at: reading.at)
            }
            let lastRevision = try Census.Revision.Record.latest.fetch.one(connection).flatMap { $0 }
            var next = (lastRevision ?? 0) + 1
            let names = Swift.Array(Swift.Set(reading.revisions.filter { !$0.revision.dirty }.map { $0.revision.repository.id.underlying }))
            var known: [Key: Int] = [:]
            try SQL::SQL.Batch.forEach(names) { chunk throws(ISO.`9075`.Error) in
                for (id, repository, head, reader) in try Census.Revision.Record.clean(in: Swift.Array(chunk)).fetch.all(connection) {
                    known[Key(repository: repository, head: head, reader: reader)] = id
                }
            }

            var joined: [Census.Run.Member] = []
            var revisions: [Census.Revision.Record] = []
            var packages: [Census.Package.Record] = []
            var dependencies: [Census.Dependency.Record] = []
            var products: [Census.Product.Record] = []
            var targets: [Census.Target.Record] = []
            var declarations: [Census.Declaration.Record] = []
            var traits: [Census.Trait.Record] = []
            var requirements: [Census.Requirement.Record] = []
            var imports: [Census.Import.Record] = []
            var failures: [Census.Failure.Record] = []
            var locks: [Census.Lock.Record] = []
            var bodies: [Census.Body.Record] = []
            var resolved: [Census.Package.ID: [Census.Reference.Resolved]] = [:]
            for reference in reading.resolved { resolved[reference.package, default: []].append(reference) }
            let uses = Census.Body.Uses(reading.resolved)
            var tracked: [Census.Query.Tracking.Revision] = []
            var seen: Set<Int> = []
            for facts in reading.revisions {
                let key = Key(facts.revision)
                if !facts.revision.dirty, let id = known[key] {
                    if seen.insert(id).inserted {
                        joined.append(.init(run: run.id, revision: .init(id), repository: facts.revision.repository))
                    }
                    continue
                }
                let id = next
                next += 1
                if !facts.revision.dirty { known[key] = id }
                seen.insert(id)
                let revision = Census.Revision.ID(id)
                joined.append(.init(run: run.id, revision: revision, repository: facts.revision.repository))
                let stored = Census.Revision.Record(facts, id: revision)
                revisions.append(stored)
                packages += facts.packages.map { .init($0, of: facts.revision.repository.id, revision: revision) }
                dependencies += facts.dependencies.map { .init($0, revision: revision) }
                products += facts.products.map { .init($0, revision: revision) }
                let exposed = facts.exposed
                var members: [Census.Revision.Exposed: UInt] = [:]
                for member in facts.members where member.access == .public {
                    members[.init(package: member.package, target: member.target), default: 0] += 1
                }
                targets += facts.targets.map {
                    let key = Census.Revision.Exposed(package: $0.package, target: $0.name)
                    return .init($0, revision: revision, exposed: exposed.contains(key), members: Cardinal(members[key] ?? 0))
                }
                var owned: [Census.Revision.Owner: [Census.Member]] = [:]
                for member in facts.members {
                    owned[.init(package: member.package, target: member.target, path: member.owner), default: []].append(member)
                }
                let declared: [Census.Declaration.Record] = facts.declarations
                    .filter { $0.access == .public }
                    .map {
                        let key = Census.Revision.Owner(package: $0.package, target: $0.target, path: $0.path)
                        let members = owned[key] ?? []
                        return .init(
                            $0,
                            revision: revision,
                            repository: facts.revision.repository.id,
                            shape: Census.Shape.text(of: $0, members: members),
                            layout: $0.hasLayout ? $0.layout(of: members) : ""
                        )
                    }
                declarations += declared
                if !facts.revision.dirty {
                    tracked.append(
                        .init(
                            repository: facts.revision.repository.id.underlying,
                            head: stored.head,
                            declarations: declared.filter(\.hasLayout)
                        )
                    )
                }
                traits += facts.traits.map { .init($0, revision: revision) }
                requirements += facts.requirements.map { .init($0, revision: revision) }
                imports += facts.imports.map { .init($0, revision: revision) }
                locks += facts.locks.map { .init($0, revision: revision) }
                let read = facts.packages.flatMap { resolved[$0.id] ?? [] }
                bodies += [Census.Body](general: facts, resolved: read, uses: uses).map { .init($0, revision: revision) }
                failures += facts.failures.map { .init($0, revision: revision, repository: facts.revision.repository.id) }
            }

            try Census.Query.Proceeding().run(connection)
            if existing == nil {
                try Census.Run.Record.insertion([Census.Run.Record(run)]).execute(connection)
            } else {
                try Census.Query.Leaving(run.id, repositories: reading.revisions.map { $0.revision.repository.id.underlying }).run(connection)
            }
            try Census.Query.Storing(revisions).run(connection)
            if let first = revisions.first?.id { try Census.Query.Stamping(from: Census.Revision.ID(first)).run(connection) }
            try Census.Query.Storing(joined).run(connection)
            try Census.Query.Storing(packages).run(connection)
            try Census.Query.Storing(dependencies).run(connection)
            try Census.Query.Storing(products).run(connection)
            try Census.Query.Storing(targets).run(connection)
            try Census.Query.Storing(declarations).run(connection)
            try Census.Query.Storing(traits).run(connection)
            try Census.Query.Storing(requirements).run(connection)
            try Census.Query.Storing(imports).run(connection)
            try Census.Query.Storing(failures).run(connection)
            try Census.Query.Storing(locks).run(connection)
            try Census.Query.Storing(bodies).run(connection)
            try Census.Query.Tracking(tracked, at: run.at).run(connection)
            return .init(run: run.id, stored: Cardinal(UInt(revisions.count)), known: Cardinal(UInt(joined.count - revisions.count)))
        }
    }
#endif
