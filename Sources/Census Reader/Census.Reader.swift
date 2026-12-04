#if Reader
    internal import Async_Fanout
    public import Census
    internal import Census_Inventory
    internal import File_System
    internal import Git
    internal import GitHub
    internal import Package_Manager
    internal import Path
    internal import Tagged
    public import Time

    extension Census {
        /// Reads every Swift package under a directory into a reading: its repositories, manifests, targets, imports,
        /// declared types and the places those types are named.
        ///
        /// It reads working trees as they are and changes nothing in them.
        public enum Reader {}
    }

    extension Census.Reader {
        /// Reads everything under `configuration.root`, writes the reading as the sixteen tables into
        /// `configuration.output`, and says what it found.
        public static func run(
            _ configuration: Configuration,
            name: Swift.String,
            at: Time.Instant,
            progress: @escaping @Sendable (Swift.String) -> Void = { _ in }
        ) async throws(Census.Reader.Error) -> Summary {
            let (reading, summary) = try await Self.reading(configuration, name: name, at: at, progress: progress)
            let output: File.Directory
            do throws(File.Path.Error) {
                output = File.Directory(try File.Path(configuration.output))
            } catch {
                throw .filesystem("cannot write into \(configuration.output): \(error)")
            }
            do throws(Census.Inventory.Error) {
                try Census.Inventory.Tables(reading).write(into: output)
            } catch {
                throw .filesystem("\(error)")
            }
            return summary
        }

        /// Reads everything under the configuration's root: each repository at its head with the facts of its
        /// packages, which is what a store ingests. The caller names the run and says when it was read. The output
        /// directory is still created, because manifests are evaluated in a scratch directory inside it, removed before
        /// this returns.
        public static func reading(
            _ configuration: Configuration,
            name: Swift.String,
            at: Time.Instant,
            progress: @escaping @Sendable (Swift.String) -> Void = { _ in }
        ) async throws(Census.Reader.Error) -> (reading: Census.Run.Reading, summary: Summary) {
            let root = configuration.root
            let fanout = configuration.fanout
            try Self.create(configuration.output)

            let discovery = Discovery(root: root, excluding: configuration.excluded)
            progress("found \(discovery.packages.count) packages in \(discovery.repositories.count) repositories")

            let read = await fanout.map(discovery.repositories) { path in
                Self.revision(path, root: root)
            }
            var revisions: [Census.Revision.Facts] = []
            for (path, revision) in zip(discovery.repositories, read) {
                guard let revision else { throw .unborn(path) }
                revisions.append(revision)
            }
            progress("read \(revisions.count) repositories")

            let scratch = configuration.output + "/.scratch"
            let total = discovery.packages.count
            let indexed = Swift.Array(discovery.packages.enumerated())
            let evaluated = await fanout.map(indexed) { offset, path in
                Self.evaluate(
                    path,
                    root: root,
                    repository: Self.enclosing(path, in: discovery.repositories),
                    scratch: scratch + "/\(offset)"
                )
            } completed: { done in
                if done % 200 == 0 || done == total { progress("evaluated \(done)/\(total) manifests") }
            }
            if let directory = Discovery.path(scratch) {
                do throws(File.System.Delete.Error) {
                    try File.Directory(directory).delete.recursive()
                } catch {}
            }

            var manifests: [Manifest] = []
            var failures: [(path: Swift.String, reason: Swift.String)] = []
            for (path, outcome) in zip(discovery.packages, evaluated) {
                switch outcome {
                case .manifest(let manifest): manifests.append(manifest)
                case .failure(let reason): failures.append((path, reason))
                }
            }
            for index in manifests.indices {
                for target in manifests[index].sources.indices { manifests[index].sources[target].package = index }
            }
            let packages = manifests
            let sources = manifests.flatMap(\.sources)

            let jobs = sources.enumerated().flatMap { offset, target in
                target.files.map { file in (target: offset, file: file) }
            }
            let fileCount = jobs.count
            let facts = await fanout.map(jobs) { job -> Facts? in
                let target = sources[job.target]
                let package = packages[target.package].path
                let relative = target.path == "." ? job.file : target.path + "/" + job.file
                guard let file = Self.file(relative) else { return nil }
                let location = Walker.Location(package: .init(package), target: target.manifest.name, file: file)
                let absolute = Self.absolute(package, root: root) + "/" + relative
                return Discovery.text(at: absolute).map { Walker.facts(source: $0, at: location) }
            } completed: { done in
                if done % 5000 == 0 || done == fileCount { progress("parsed \(done)/\(fileCount) files") }
            }

            let assembly = Assembly(
                root: root,
                revisions: revisions,
                manifests: manifests,
                sources: sources,
                files: zip(jobs, facts).map { ($0.target, $0.file, $1) },
                failures: failures
            )
            return try assembly.reading(name: name, at: at)
        }

        static func create(_ directory: Swift.String) throws(Census.Reader.Error) {
            let path: File.Path
            do throws(File.Path.Error) {
                path = try File.Path(directory)
            } catch {
                throw .filesystem("cannot create \(directory): \(error)")
            }
            do throws(File.System.Create.Directory.Error) {
                try File.Directory(path).create.recursive()
            } catch {
                throw .filesystem("cannot create \(directory): \(error)")
            }
        }

        static func absolute(_ relative: Swift.String, root: Swift.String) -> Swift.String {
            relative == "." ? root : root + "/" + relative
        }

        /// The nearest repository directory enclosing `path`.
        static func enclosing(_ path: Swift.String, in repositories: [Swift.String]) -> Swift.String {
            func depth(_ repository: Swift.String) -> Swift.Int { repository == "." ? 0 : repository.count }
            var best: Swift.String?
            for repository in repositories
            where repository == "." || path == repository || path.hasPrefix(repository + "/") {
                if best.map({ depth(repository) > depth($0) }) ?? true { best = repository }
            }
            return best ?? ""
        }

        /// The repository at `path` as Git reports it now, with what its `.github/metadata.yaml` states; none when it
        /// has no commit.
        static func revision(_ path: Swift.String, root: Swift.String) -> Census.Revision.Facts? {
            let git = Git.Client()
            guard let directory = Discovery.path(absolute(path, root: root)) else { return nil }
            let head: Git.Object.ID
            do throws(Git.Client.Error) {
                head = try git.head(at: directory)
            } catch {
                return nil
            }
            var origin: GitHub.Repository.Slug?
            do throws(Git.Client.Error) {
                origin = GitHub.Repository.Slug(origin: try git.remote("origin", at: directory))
            } catch {}
            var dirty = false
            do throws(Git.Client.Error) {
                dirty = !(try git.status(at: directory).isEmpty)
            } catch {}
            let metadata = Discovery.text(at: absolute(path, root: root) + "/.github/metadata.yaml")
            return .init(
                revision: .init(
                    repository: .init(id: .init(path), origin: origin, organization: origin?.owner ?? ""),
                    commit: head,
                    dirty: dirty
                ),
                metadata: metadata.map(Census.Revision.Metadata.init(yaml:)) ?? .init()
            )
        }

        /// `text` as a file's path in its package, or nil when it is none.
        static func file(_ text: Swift.String) -> Path::Path? {
            do throws(Path::Path.Error) {
                return try Path::Path(validating: text)
            } catch {
                return nil
            }
        }

        static func evaluate(
            _ path: Swift.String,
            root: Swift.String,
            repository: Swift.String,
            scratch: Swift.String
        ) -> Evaluated {
            let directory = absolute(path, root: root)
            let evaluation: Package.Manifest.Evaluation
            do throws(Package.Manager.Error) {
                let validated: File.Directory
                do throws(File.Path.Error) {
                    validated = File.Directory(try File.Path(directory))
                } catch {
                    return .failure("not a path: \(error)")
                }
                evaluation = try Package.Manager().evaluation(at: validated, timeout: .seconds(180), scratch: scratch)
            } catch {
                return .failure(Self.reason(error))
            }
            let sources = evaluation.targets.map { target in
                let relative = Self.sourceDirectory(target, package: directory)
                let files = relative.isEmpty ? [] : Discovery.swiftFiles(in: directory, target: relative)
                return Sources(package: 0, manifest: target, path: relative, files: files)
            }
            return .manifest(.init(path: path, repository: repository, evaluation: evaluation, sources: sources))
        }

        /// The target's directory relative to the package: its `path:`, else
        /// the first of SwiftPM's conventional directories that exists.
        static func sourceDirectory(_ target: Package.Manifest.Target, package: Swift.String) -> Swift.String {
            if let path = target.path {
                var text = "\(path)"
                if text.hasPrefix("./") { text = Swift.String(text.dropFirst(2)) }
                if text.hasSuffix("/") { text = Swift.String(text.dropLast()) }
                return text.isEmpty ? "." : text
            }
            let name = target.name.underlying
            let parents: [Swift.String] =
                switch target.kind {
                case .test: ["Tests", "Sources", "Source", "src", "srcs"]
                case .plugin: ["Plugins"]
                case .binary: []
                default: ["Sources", "Source", "src", "srcs"]
                }
            for parent in parents where Discovery.isDirectory(package + "/" + parent + "/" + name) {
                return parent + "/" + name
            }
            return ""
        }

        static func reason(_ error: Package.Manager.Error) -> Swift.String {
            switch error {
            case .command(let termination, let stderr):
                let text = Swift.String(decoding: stderr, as: Swift.UTF8.self)
                let lines = text.split(separator: "\n").map { $0.trimmingCharacters() }.filter { !$0.isEmpty }
                let errors = lines.filter { $0.contains("error:") }
                let chosen = (errors.isEmpty ? Swift.Array(lines.suffix(3)) : Swift.Array(errors.prefix(3)))
                    .joined(separator: " | ")
                let clipped = chosen.count > 600 ? Swift.String(chosen.prefix(600)) + "…" : chosen
                return "dump-package failed (\(termination)): \(clipped)"

            case .timedOut: return "dump-package timed out after 180 seconds"
            case .execution: return "could not start swift"
            case .output: return "dump-package wrote nothing"
            case .manifest: return "dump-package's output did not decode as a manifest evaluation"
            default: return "\(error)"
            }
        }
    }

    extension Swift.String {
        func trimmingSuffix(_ suffix: Swift.String) -> Swift.String {
            var text = self
            while text.hasSuffix(suffix) { text.removeLast(suffix.count) }
            return text
        }
    }

    extension Swift.Substring {
        func trimmingCharacters() -> Swift.String {
            var slice = self[...]
            while let first = slice.first, first.isWhitespace { slice.removeFirst() }
            while let last = slice.last, last.isWhitespace { slice.removeLast() }
            return Swift.String(slice)
        }
    }
#endif
