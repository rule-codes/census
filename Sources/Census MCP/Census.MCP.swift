#if MCP
    import Cardinal
    public import Census
    import Census_API
    import Census_Inventory
    public import GitHub
    public import JSON
    public import MCP
    import Operation
    import Tagged

    extension Census {
        public enum MCP {}
    }

    extension Census.MCP {
        public static func server(_ pages: Census.Pages, version: Swift.String) -> MCP.Server {
            MCP.Server(
                name: "census",
                version: version,
                instructions: """
                    census holds facts about a fleet of Swift packages and asks the fleet rules of them. \
                    census_worklist is what there is to do, package by package, and for one repository also its latest \
                    checks and lint counts; census_findings what each rule finds; census_runs the runs stored. Every \
                    answer of these is the latest run unless a run number is given. census_checks is the latest check \
                    of each repository on each kind of build (green, red, excepted, empty: nothing to judge, or \
                    offplatform: the package is not for that platform), and census_lint the latest \
                    count of each lint tool's findings in each repository, both as the sweeps recorded them; a tool \
                    that could not measure a repository is unmeasured and has no count. census_rules is the lint by \
                    rule: the fleet's totals, a repository's counts, or the repositories that hold one rule. \
                    census_sweeps is the sweeps kept, newest first, with their toolchain, runner time and the size \
                    of the database; with a sweep number, its jobs and parts with their times and the lint totals \
                    after it. census_harness is the latest result of the harness (fix, rename, retire) in each \
                    repository: whether the tool's change was kept, why, and the findings before and after; a kept \
                    change is in the repository only once it was applied there. census_loosenings is the test \
                    expectations that commits removed or loosened, as the sweeps found them, newest first: each with \
                    its repository, commit, file, line, kind and whether the commit's message names the test. census_traits is what each manifest of one repository asks of \
                    each dependency and what it has to: the traits behind each product it takes, and the traits it \
                    names without need. census_burden is what each library makes its users resolve and not build: per \
                    dependency the products and traits behind which it is taken, and per user the packages it resolves \
                    only for that, and those a trait keeps away. census_counts is the latest allocation count of each repository: each \
                    public call with its count, what it expects and whether it held, and each declaration not counted \
                    with its reason; with them the hop count and the hidden-dependency count of each repository: how \
                    many functions of its default-trait release build read state no parameter gives them (a task \
                    local, global storage, the clock, randomness, the environment, files, the network, other \
                    processes), and for one repository each function where such a dependency comes in, with its lines. \
                    census_ready says whether each repository is ready for its tag at the head the \
                    census read last, and names what is missing: lint findings, a check that does not pass, validate not green; it lists the \
                    repository's exceptions with their issues. A check passes when it is green, empty or offplatform, \
                    or excepted while an exception whose issue is open excepts it; an excepted check with no such \
                    exception is missing as an exception without an open issue. census_results is every result kept \
                    of one repository: those of the newest 10 sweeps of each kind and its latest of each kind, with \
                    its reason, tests and test seconds; census_days its \
                    daily summaries over 90 days. census_catalogue is the fleet's libraries, by class, each with its \
                    class, its depth, its products, what it takes and what takes it; census_package is one of them; \
                    census_status is what the latest checks found, kind by kind, and every exception with its issue. census_placement is census's \
                    inventory of each public repository: where it is held, its class, the family of its README, its \
                    platforms, Embedded target, a fork's upstream and the version it matches, how its CI runs, and its depth. \
                    census_thinning surfaces top-layer thinning opportunities: top-heavy downstream repositories (leaves, \
                    hosts, instances) and low-level modules imported repeatedly across downstream repositories. \
                    census_namesakes lists each public nested type whose last name has the concept of an atom that its \
                    package does not take: a question whether the atom can be used, never a verdict. census_settled \
                    lists each public type of a library that is not frozen and kept its layout over several heads: a \
                    question whether to freeze it. census_locks lists every stored lock of the fleet, in sources and \
                    in tests, with its type and the reason written at its declaration: a list, never a verdict. census_roles \
                    answers which package plays a role: each library with what it is for, and every other repository \
                    that declares its top-level name. census_interface gives the public interface of one repository at the \
                    head it was last read: every public declaration with its signature and its conformances, from the \
                    symbol graph. census_coverage gives which functions of one repository's libraries its tests ran, \
                    and census_conformances which of Sendable, Equatable and Hashable its public value types have, \
                    could have, or state without need; each stands beside the check of its kind. census_unused lists \
                    the public names of one repository that no other repository of the fleet uses: a report that gates \
                    nothing.
                    """,
                tools: tools(pages)
            )
        }

        static func limit(_ arguments: JSON) throws(Refusal) -> Cardinal? {
            if arguments["limit"].isNull { return nil }
            guard let value = Swift.Int(arguments["limit"]), value > 0 else { throw .unreadable("limit is no positive number") }
            return Cardinal(UInt(value))
        }

        static func tools(_ pages: Census.Pages) -> [MCP.Server.Tool] {
            let run: (Swift.String, JSON) = ("run", .object([("type", "integer"), ("description", "The run asked; the latest when not given.")]))
            let repository: (Swift.String, JSON) = (
                "repository", .object([("type", "string"), ("description", "owner/name of one repository; every repository when not given.")])
            )
            let kind: (Swift.String, JSON) = (
                "kind",
                .object([
                    ("type", "string"), ("enum", .array(Census.Check.Kind.allCases.map { .string($0.description) })),
                    ("description", "One kind of build; every kind when not given."),
                ])
            )
            let state: (Swift.String, JSON) = (
                "state",
                .object([
                    ("type", "string"), ("enum", .array(Census.Check.State.allCases.map { .string($0.description) })),
                    ("description", "Only the repositories whose latest check is in this state; every state when not given."),
                ])
            )
            let tool: (Swift.String, JSON) = (
                "tool",
                .object([
                    ("type", "string"), ("enum", .array(Census.Lint.Tool.allCases.map { .string($0.description) })),
                    ("description", "One lint tool; every tool when not given."),
                ])
            )
            let needed: (Swift.String, JSON) = (
                "repository", .object([("type", "string"), ("description", "owner/name of the repository.")])
            )
            let sweep: (Swift.String, JSON) = (
                "sweep", .object([("type", "integer"), ("description", "One sweep's number: that sweep with its jobs and lint totals.")])
            )
            let limit: (Swift.String, JSON) = (
                "limit", .object([("type", "integer"), ("description", "At most this many newest rows (for results: of each kind); every row when not given.")])
            )
            let harnessTool: (Swift.String, JSON) = (
                "tool",
                .object([
                    ("type", "string"), ("enum", .array(["fix", "rename", "retire"])),
                    ("description", "One tool of the harness; every tool when not given."),
                ])
            )
            let lintRule: (Swift.String, JSON) = (
                "rule",
                .object([
                    ("type", "string"),
                    ("description", "One lint rule as its tool names it, such as forwarder; with it, each repository that holds it."),
                ])
            )
            let rule: (Swift.String, JSON) = (
                "rule", .object([("type", "string"), ("enum", .array(Census.Rule.allCases.map { .string($0.description) })), ("description", "One rule; every rule when not given.")])
            )
            return [
                Self.tool("census_worklist", "What there is to do in the fleet: each finding with the action of its rule, by package.", [run, repository]) { arguments throws(Refusal) in
                    .worklist(.init(run: try Self.run(arguments), repository: Self.text(arguments["repository"]).map { Census.Repository.ID($0) }))
                },
                Self.tool("census_findings", "What the fleet rules find, rule by rule.", [run, rule]) { arguments throws(Refusal) in
                    var named: Census.Rule?
                    if let text = Self.text(arguments["rule"]) {
                        guard let found = Census.Rule(rawValue: text) else { throw .unreadable("rule \(text) is none of the rules") }
                        named = found
                    }
                    return .findings(.init(run: try Self.run(arguments), rule: named))
                },
                Self.tool(
                    "census_catalogue",
                    "The fleet's libraries, by class: each with its class, its depth (0 when it depends on no package of the fleet, otherwise one more than its deepest dependency), the products it vends, the libraries it takes and those that take it.",
                    [
                        (
                            "class",
                            .object([
                                ("type", "string"), ("enum", .array(Census.Repository.Class.libraries.map { .string($0.description) })), ("description", "One class; every class when not given."),
                            ])
                        ),
                        ("name", .object([("type", "string"), ("description", "Text a library's name holds; every library when not given.")])),
                    ]
                ) { arguments throws(Refusal) in
                    let stated = try Self.word(arguments, "class", as: Census.Repository.Class.self)
                    if let stated, !Census.Repository.Class.libraries.contains(stated) {
                        throw .unreadable("class \(stated) is none of \(Census.Repository.Class.libraries.map(\.rawValue).joined(separator: ", "))")
                    }
                    return .catalogue(.init(stated: stated, name: Self.text(arguments["name"])))
                },
                Self.tool(
                    "census_package",
                    "One library of the catalogue: its class, its depth, the products it vends, the libraries it takes and those that take it.",
                    [("repository", .object([("type", "string"), ("description", "The library, as owner/name.")]))]
                ) { arguments throws(Refusal) in
                    guard let repository = Self.text(arguments["repository"]) else { throw .unreadable("repository is not given") }
                    return .entry(.init(repository: Census.Repository.ID(repository)))
                },
                Self.tool(
                    "census_status",
                    "How the catalogue's libraries stand at their latest checks, platform by platform (excepted counted with those of them no exception with an open issue excepts, empty and offplatform apart), every exception with its issue, and how many items the work list holds.",
                    []
                ) {
                    _ throws(Refusal) in
                    .status(.init())
                },
                Self.tool("census_runs", "The runs stored, oldest first.", []) { _ throws(Refusal) in
                    .runs(.init())
                },
                Self.tool(
                    "census_checks",
                    "The latest check of each repository on each kind of build: whether its build and tests passed.",
                    [repository, kind, state]
                ) { arguments throws(Refusal) in
                    .checks(
                        .init(
                            repository: Self.text(arguments["repository"]).map { Census.Repository.ID($0) },
                            kind: try Self.word(arguments, "kind", as: Census.Check.Kind.self),
                            state: try Self.word(arguments, "state", as: Census.Check.State.self)
                        )
                    )
                },
                Self.tool("census_lint", "The latest count of each lint tool's findings in each repository.", [repository, tool]) {
                    arguments throws(Refusal) in
                    .lint(
                        .init(
                            repository: Self.text(arguments["repository"]).map { Census.Repository.ID($0) },
                            tool: try Self.word(arguments, "tool", as: Census.Lint.Tool.self)
                        )
                    )
                },
                Self.tool(
                    "census_rules",
                    "The latest lint counts by rule: the fleet's totals of each tool, rule and severity, and the counts of one repository or of one rule.",
                    [repository, tool, lintRule]
                ) { arguments throws(Refusal) in
                    .rules(
                        .init(
                            repository: Self.text(arguments["repository"]).map { Census.Repository.ID($0) },
                            tool: try Self.word(arguments, "tool", as: Census.Lint.Tool.self),
                            rule: Self.text(arguments["rule"])
                        )
                    )
                },
                Self.tool(
                    "census_sweeps",
                    "The sweeps kept, newest first, and the size of census's database; one sweep with its jobs, their times and its lint totals.",
                    [kind, sweep, limit]
                ) { arguments throws(Refusal) in
                    var number: Census.Sweep.ID?
                    if !arguments["sweep"].isNull {
                        guard let value = Swift.Int(arguments["sweep"]), value > 0 else { throw .unreadable("sweep is no sweep number") }
                        number = Census.Sweep.ID(value)
                    }
                    return .sweeps(.init(kind: try Self.word(arguments, "kind", as: Census.Check.Kind.self), sweep: number, limit: try Self.limit(arguments)))
                },
                Self.tool(
                    "census_plans",
                    "The plans of the sweeps that run now, started in the last 8 hours, newest first: each with its kind, its run, when it started, and each part with its repositories.",
                    []
                ) { _ throws(Refusal) in
                    .plans(.init())
                },
                Self.tool(
                    "census_results",
                    """
                    Every result of one repository in the newest 10 sweeps of each kind, and its latest result of \
                    each kind, newest first: state, reason, tests and test seconds.
                    """,
                    [needed, kind, limit]
                ) { arguments throws(Refusal) in
                    guard let repository = Self.text(arguments["repository"]) else { throw .unreadable("repository is needed") }
                    return .results(.init(repository: .init(repository), kind: try Self.word(arguments, "kind", as: Census.Check.Kind.self), limit: try Self.limit(arguments)))
                },
                Self.tool(
                    "census_counts",
                    "The latest allocation count of each repository: each public call counted with its count, what it expects and whether it held, and each declaration not counted with its reason. With it the hop count, and the hidden-dependency count: how many functions read state no parameter gives them, by kind; for one repository also each function where a hidden dependency comes in, with its kinds and lines.",
                    [repository]
                ) { arguments throws(Refusal) in
                    .counts(.init(repository: Self.text(arguments["repository"]).map { Census.Repository.ID($0) }))
                },
                Self.tool(
                    "census_ready",
                    "Whether each repository is ready for its tag at the head the census read last, what is missing (lint findings, platform checks, validate and allocations; an excepted check without an exception whose issue is open), and its exceptions with their issues.",
                    [repository]
                ) { arguments throws(Refusal) in
                    .ready(.init(repository: Self.text(arguments["repository"]).map { Census.Repository.ID($0) }))
                },
                Self.tool(
                    "census_harness",
                    "The latest result of the harness in each repository for each tool: whether its change was kept, why, and the findings before and after.",
                    [repository, harnessTool]
                ) { arguments throws(Refusal) in
                    .harness(.init(repository: Self.text(arguments["repository"]).map { Census.Repository.ID($0) }, tool: Self.text(arguments["tool"])))
                },
                Self.tool(
                    "census_loosenings",
                    "The test expectations that commits removed or loosened, as the sweeps found them, newest first and at most 100: each with its repository, commit, file, line and kind (expectation, test, suite, disabled, known issue, tolerance, reference), the test, and whether the commit's message names the test or its file.",
                    [repository]
                ) { arguments throws(Refusal) in
                    .loosenings(.init(repository: Self.text(arguments["repository"]).map { Census.Repository.ID($0) }))
                },
                Self.tool(
                    "census_traits",
                    "What each manifest of one repository asks of each dependency, and what it has to: the traits it names, the traits behind each product it takes, and the traits it names without need.",
                    [run, needed]
                ) { arguments throws(Refusal) in
                    guard let repository = Self.text(arguments["repository"]) else { throw .unreadable("repository is needed") }
                    return .traits(.init(run: try Self.run(arguments), repository: .init(repository)))
                },
                Self.tool(
                    "census_burden",
                    "What a library makes its users resolve and build that they do not use, from the manifests of the run as SwiftPM resolves them: per dependency the library's targets and products that take it and the traits behind which every one takes it (none: unconditional); per user the products it takes, the library's traits it has on, the library's dependencies it builds, those it resolves and does not build (unbuilt), every package it resolves only because of those (resolved), and the dependencies a trait it does not enable keeps away (kept). With a repository, its libraries; without, every library some user resolves a package of for nothing or is kept from one.",
                    [run, repository]
                ) { arguments throws(Refusal) in
                    .burden(.init(run: try Self.run(arguments), repository: Self.text(arguments["repository"]).map { Census.Repository.ID($0) }))
                },
                Self.tool(
                    "census_interface",
                    "The public interface of one repository, read from the symbol graph the compiler writes for its own modules at the head given: per module, every public declaration with its kind, its name, its signature and its conformances (each with the conditions under which it holds), and the whole as text. It is the interface on the platform it was read on; code only another platform compiles is not in it.",
                    [needed]
                ) { arguments throws(Refusal) in
                    guard let repository = Self.text(arguments["repository"]) else { throw .unreadable("repository is needed") }
                    return .symbols(.init(repository: .init(repository)))
                },
                Self.tool(
                    "census_coverage",
                    "Which functions of one repository's library targets its tests executed, at the head last read: per function its target, file, line and run count, each public declaration absent on the platform it was read on, the lines executed, whether the tests passed, and the state (green, red or excepted) that stands beside the check of kind coverage. From rule codes coverage --json.",
                    [needed]
                ) { arguments throws(Refusal) in
                    guard let repository = Self.text(arguments["repository"]) else { throw .unreadable("repository is needed") }
                    return .coverage(.init(repository: .init(repository)))
                },
                Self.tool(
                    "census_conformances",
                    "Whether Sendable, Equatable and Hashable hold for each public struct and enum of one repository, as another module sees them, at the head last read: each answer declared, inferred, missing, absent or unknown, with its finding (possible and missing, declared and inferred) and the state (green, red or excepted) that stands beside the check of kind conformances. From rule codes conformances --json.",
                    [needed]
                ) { arguments throws(Refusal) in
                    guard let repository = Self.text(arguments["repository"]) else { throw .unreadable("repository is needed") }
                    return .conformances(.init(repository: .init(repository)))
                },
                Self.tool(
                    "census_unused",
                    "The public names of one repository's library targets and which other repositories of the fleet use each, at the head last read: per symbol its module, kind and word, and the dependents whose sources or tests spell it. A name no dependent spells is unused. A report: it gates nothing. From rule codes unused --json.",
                    [needed]
                ) { arguments throws(Refusal) in
                    guard let repository = Self.text(arguments["repository"]) else { throw .unreadable("repository is needed") }
                    return .unused(.init(repository: .init(repository)))
                },
                Self.tool(
                    "census_days",
                    "The daily summaries of one repository over the last 90 days, newest first: sweeps, green, red, median and longest test seconds.",
                    [needed, kind]
                ) { arguments throws(Refusal) in
                    guard let repository = Self.text(arguments["repository"]) else { throw .unreadable("repository is needed") }
                    return .days(.init(repository: .init(repository), kind: try Self.word(arguments, "kind", as: Census.Check.Kind.self)))
                },
                Self.tool(
                    "census_thinning",
                    "Top-layer thinning opportunities: top-heavy downstream repositories (leaves, hosts, instances) and low-level framework or low-depth library modules imported repeatedly across downstream repositories.",
                    [run, repository]
                ) { arguments throws(Refusal) in
                    .thinning(.init(run: try Self.run(arguments), repository: Self.text(arguments["repository"]).map { Census.Repository.ID($0) }))
                },
                Self.tool(
                    "census_shapes",
                    "Groups of public types of different repositories with the same shape under different names: structs whose stored properties have the same types in the same order (two or more, the type's own generic parameters by position), and enums with the same case names. Largest group first. A question, never a verdict. `unread` lists the repositories not yet read for their shapes.",
                    [run, ("repository", .object([("type", "string"), ("description", "owner/name: only the groups this repository has a type in; every group when not given.")]))]
                ) { arguments throws(Refusal) in
                    .shapes(.init(run: try Self.run(arguments), repository: Self.text(arguments["repository"]).map { Census.Repository.ID($0) }))
                },
                Self.tool(
                    "census_locks",
                    "Every stored lock of the fleet as the latest read found it, in sources and in tests: repository, enclosing type, property name, lock type, file and line, and the reason written at its declaration (`// REASON:`) where there is one. A lock is a stored property, also a static or global one, of type Lock, Lock.Spin, Mutex, Async.Mutex, Kernel.Thread.Mutex, Kernel.Thread.Condition, Synchronizer.Blocking and its forms, Thread.Executor.Wait.Condvar, Async.Semaphore made with capacity 1, or a Foundation, Dispatch or OS lock. A list, never a verdict and never a finding. `unread` lists the repositories not yet read for their locks.",
                    [run, ("repository", .object([("type", "string"), ("description", "owner/name: only the locks of this repository; every lock when not given.")]))]
                ) { arguments throws(Refusal) in
                    .locks(.init(run: try Self.run(arguments), repository: Self.text(arguments["repository"]).map { Census.Repository.ID($0) }))
                },
                Self.tool(
                    "census_namesakes",
                    "Each public nested type whose last name has the concept of an atom that its package does not take, by atom: where an atom may be reused. A question, never a verdict: X.Y may stand beside Y where they differ in meaning.",
                    [run, ("atom", .object([("type", "string"), ("description", "owner/name of one atom; every atom when not given.")]))]
                ) { arguments throws(Refusal) in
                    .namesakes(.init(run: try Self.run(arguments), atom: Self.text(arguments["atom"]).map { Census.Repository.ID($0) }))
                },
                Self.tool(
                    "census_settled",
                    "Each public struct or enum with cases of a library that is not @frozen and kept its layout (stored properties, or cases) over \(Census.Settled.heads) heads of its repository or more, most heads first, with its layout. A question whether to freeze it, never a verdict. A type with a `// UNFROZEN:` comment before it is meant to change and is not listed.",
                    [run, ("repository", .object([("type", "string"), ("description", "owner/name: only this repository's types; every library's when not given.")]))]
                ) { arguments throws(Refusal) in
                    .settled(.init(run: try Self.run(arguments), repository: Self.text(arguments["repository"]).map { Census.Repository.ID($0) }))
                },
                Self.tool(
                    "census_roles",
                    "Which package plays a role: each library of the fleet by name, with its class, what it is for (its description), and every other repository that declares a public top-level type of its name. A role has one holder: code reaches the role through that package. `others` is a question, never a verdict.",
                    [
                        run,
                        (
                            "role",
                            .object([
                                ("type", "string"),
                                (
                                    "description",
                                    "Words of the role asked, such as lock, json or typed statements: only the libraries whose name or description holds every word, the one named so first; every library when not given."
                                ),
                            ])
                        ),
                    ]
                ) { arguments throws(Refusal) in
                    .roles(.init(run: try Self.run(arguments), role: Self.text(arguments["role"])))
                },
            ].map { $0(pages) } + [placement(pages)]
        }

        public static func placement(_ pages: Census.Pages) -> MCP.Server.Tool {
            let tool = Self.tool(
                "census_placement",
                "census's inventory of each repository, by owner and then by name, the one place a repository's data is kept: its owner, whether it is public, whether it is archived, its class (null when none is stated), and, where stated, its README's family (readme), platforms, embedded-target, a fork's upstream, the version it matches, its upstream's newest version, how many tests of its upstream its latest test run ran and how many passed (upstream-tests, upstream-passing) and the accepted differences its README lists (differences), a fork's tags whose commit is in its upstream's history (tagged), the organization it belongs in (organization), whether it is a platform package (platform, true or absent) and its layer (layer), and how its CI runs (ci); and its depth in the latest run when it is a library the run places.",
                [
                    ("owner", .object([("type", "string"), ("description", "One organization or account; every owner when not given.")])),
                    ("repository", .object([("type", "string"), ("description", "owner/name of one repository; every repository when not given.")])),
                ]
            ) { arguments throws(Refusal) in
                .placement(
                    .init(
                        owner: Self.text(arguments["owner"]).map { GitHub.Owner.Login($0) },
                        repository: Self.text(arguments["repository"]).map { Census.Repository.ID($0) }
                    )
                )
            }
            return tool(pages)
        }
    }

    extension Census.MCP {
        public typealias Stating =
            @Sendable (
                _ changes: [(GitHub.Repository.Slug, Census.Repository.Statement.Change)],
                _ placing: [Census.Placement],
                _ renames: [Census.Placement.Rename]
            ) async throws(Census.MCP.Fault) -> Swift.Result<Swift.Int, Census.Repository.Statement.Refusal>

        public static func state(_ state: @escaping Stating) -> MCP.Server.Tool {
            let word: JSON = .object([("type", "string")])
            let row: JSON = .object([
                ("type", "object"),
                ("required", .array(["repository"])),
                (
                    "properties",
                    .object([
                        ("repository", .object([("type", "string"), ("description", "owner/name of the repository.")])),
                        ("class", .object([("type", "string"), ("enum", .array(Census.Repository.Class.allCases.map { .string($0.description) }))])),
                        ("readme", .object([("type", "string"), ("description", "The README's family, a letter such as E.")])),
                        ("platforms", .object([("type", "array"), ("items", word), ("description", "Such as apple, linux, windows, embedded; none is every platform.")])),
                        ("embedded-target", .object([("type", "string"), ("description", "The target the Embedded sweep builds.")])),
                        ("upstream", .object([("type", "string"), ("description", "A fork's upstream, as its URL.")])),
                        ("matches", .object([("type", "string"), ("description", "The upstream version a fork matches.")])),
                        ("ci", .object([("type", "string"), ("description", "per-issue for reproducers its own workflow runs one by one.")])),
                        ("role", .object([("type", "string"), ("description", "The role it holds in the fleet, in a few words, such as: contracts. census_roles answers by it.")])),
                        ("latest", .object([("type", "string"), ("description", "The newest version tag of a fork's upstream, such as 1.4.3; census latest states it.")])),
                        (
                            "organization",
                            .object([
                                ("type", "string"),
                                ("description", "The organization it belongs in, one of the fleet's organizations; its owner is where it is held now."),
                            ])
                        ),
                        (
                            "layer",
                            .object([
                                ("type", "string"),
                                ("enum", .array(Census.Repository.Layer.allCases.map { .string($0.description) })),
                                (
                                    "description",
                                    "The layer of a platform package, one that binds an operating system or its standard: standard (iso-9945), retry (posix), system (one system's own calls), joined (one system joined with the retry layer) or kernel (every system under one name). Null when it is no platform package. A package takes no platform package of a higher layer; the lint reads it."
                                ),
                            ])
                        ),
                        (
                            "upstream-tests",
                            .object([("type", "integer"), ("description", "How many tests of its upstream a fork's latest test run ran; stated with upstream-passing. census fork states it.")])
                        ),
                        ("upstream-passing", .object([("type", "integer"), ("description", "How many of them passed.")])),
                        ("differences", .object([("type", "array"), ("items", word), ("description", "The accepted differences a fork's README lists, one text each; census fork reads them.")])),
                        (
                            "exceptions",
                            .object([
                                ("type", "array"),
                                (
                                    "items",
                                    .object([
                                        ("type", "object"),
                                        ("required", .array(["kind", "issue", "who"])),
                                        (
                                            "properties",
                                            .object([
                                                ("kind", .object([("type", "string"), ("enum", .array(Census.Check.Kind.allCases.map { .string($0.description) }))])),
                                                ("issue", .object([("type", "string"), ("description", "The open issue whose work ends the exception, as owner/name#number.")])),
                                                ("who", .object([("type", "string"), ("description", "Who states the exception.")])),
                                            ])
                                        ),
                                    ])
                                ),
                                (
                                    "description",
                                    "The repository's exceptions, the whole list: each excepts it from one kind of check while its issue is open. An excepted check passes only with one. Empty when it has none."
                                ),
                            ])
                        ),
                        (
                            "tagged",
                            .object([
                                ("type", "array"), ("items", word),
                                (
                                    "description",
                                    "The tags of a fork whose commit, annotated tags peeled, is in its upstream's history, each as its name and its commit; empty when it holds none. census latest reads them."
                                ),
                            ])
                        ),
                        (
                            "visibility",
                            .object([("type", "string"), ("enum", .array(["public", "private", "internal"])), ("description", "Where it is held, for a repository the inventory does not hold yet.")])
                        ),
                        ("archived", .object([("type", "boolean"), ("description", "Whether it is archived, for a repository the inventory does not hold yet.")])),
                        (
                            "formerly",
                            .object([("type", "string"), ("description", "For a renamed repository, the owner/name the inventory still holds it under: its row moves to the new name.")])
                        ),
                    ])
                ),
            ])
            return MCP.Server.Tool(
                name: "census_state",
                description:
                    "States what census's inventory holds of repositories: each one's class, README family, platforms, Embedded target, a fork's upstream, the version it matches, its upstream's newest version, the counts of its upstream's tests and its accepted differences, a fork's tags on its upstream's history, the organization it belongs in, the layer of a platform package, how its CI runs, and its exceptions, each from one kind of check with the open issue that ends it. Each field a row names takes its value; each field it does not name keeps what was stated of it. A field named as null, an empty text or an empty list clears it. A repository the inventory does not hold yet needs its visibility and whether it is archived; a renamed one needs the name it had instead (formerly), and keeps its one row.",
                input: .object([
                    ("type", "object"),
                    ("required", .array(["repositories"])),
                    ("properties", .object([("repositories", .object([("type", "array"), ("items", row)]))])),
                ]),
                environment: .modified,
                call: { arguments in
                    var statements: [(GitHub.Repository.Slug, Census.Repository.Statement.Change)] = []
                    var placing: [Census.Placement] = []
                    var renames: [Census.Placement.Rename] = []
                    for (index, row) in (arguments["repositories"].array ?? []).enumerated() {
                        guard let repository = GitHub.Repository.Slug(Swift.String(row["repository"])) else {
                            return failure("repository \(index) is no owner/name")
                        }
                        do throws(Census.Inventory.Error) {
                            statements.append((repository, try Census.Repository.Statement.Change(row, of: repository)))
                        } catch {
                            return failure("\(error)")
                        }
                        if let visibility = GitHub.Repository.Visibility(rawValue: Swift.String(row["visibility"])) {
                            placing.append(.init(repository: repository, visibility: visibility, archived: Bool(row["archived"]) ?? false))
                        }
                        if row["formerly"].isString {
                            guard let former = GitHub.Repository.Slug(Swift.String(row["formerly"])) else {
                                return failure("formerly of repository \(index) is no owner/name")
                            }
                            renames.append(.init(of: former, to: repository))
                        }
                    }
                    guard !statements.isEmpty else { return failure("repositories names none") }
                    do throws(Census.MCP.Fault) {
                        switch try await state(statements, placing, renames) {
                        case .success(let count):
                            return ModelContextProtocol.Tool.Call.Result(value: .object([("stated", .number(count))]), layout: .indented)

                        case .failure(let refusal):
                            return failure("\(refusal)")
                        }
                    } catch {
                        return failure(error.answer(writing: "census's inventory"))
                    }
                }
            )
        }
    }

    extension Census.MCP {
        public typealias Judging = @Sendable ([Census.Verdict]) async throws(Census.MCP.Fault) -> Swift.Int

        public static func judge(_ judge: @escaping Judging) -> MCP.Server.Tool {
            let row: JSON = .object([
                ("type", "object"),
                ("required", .array(["report", "verdict", "reason"])),
                (
                    "properties",
                    .object([
                        (
                            "report",
                            .object([
                                ("type", "string"), ("enum", .array(Census.Verdict.Report.allCases.map { .string($0.description) })),
                                ("description", "namesake: one type of census_namesakes; shape: one group of census_shapes."),
                            ])
                        ),
                        ("repository", .object([("type", "string"), ("description", "For a namesake: owner/name of the repository that declares the type.")])),
                        ("path", .object([("type", "string"), ("description", "For a namesake: the type's path, such as Eigen.Pair.")])),
                        ("kind", .object([("type", "string"), ("description", "For a shape: its kind, struct or enum.")])),
                        ("shape", .object([("type", "string"), ("description", "For a shape: its text, as census_shapes gives it.")])),
                        (
                            "verdict",
                            .object([
                                ("type", "string"), ("enum", .array(Census.Verdict.Judgement.allCases.map { .string($0.description) })),
                                ("description", "duplicate: it repeats a type the fleet holds, and a job removes it; different: it differs in meaning and stays."),
                            ])
                        ),
                        ("job", .object([("type", "integer"), ("description", "For a duplicate: the number of the job in the coordination that removes it.")])),
                        ("reason", .object([("type", "string"), ("description", "Why, in one sentence.")])),
                    ])
                ),
            ])
            return MCP.Server.Tool(
                name: "census_verdict",
                description:
                    "States the verdict on types that census_namesakes or census_shapes lists, in the place of an earlier verdict on the same type or shape: a duplicate with the job that removes it, or different in meaning with the reason.",
                input: .object([
                    ("type", "object"),
                    ("required", .array(["verdicts"])),
                    ("properties", .object([("verdicts", .object([("type", "array"), ("items", row)]))])),
                ]),
                environment: .modified,
                call: { arguments in
                    var verdicts: [Census.Verdict] = []
                    for (index, row) in (arguments["verdicts"].array ?? []).enumerated() {
                        guard let judgement = Census.Verdict.Judgement(rawValue: Swift.String(row["verdict"])) else {
                            return failure("verdict \(index) is neither duplicate nor different")
                        }
                        let job = Swift.Int(row["job"])
                        let reason = Swift.String(row["reason"])
                        let verdict: Census.Verdict
                        switch Census.Verdict.Report(rawValue: Swift.String(row["report"])) {
                        case .namesake?:
                            guard let repository = text(row["repository"]), let path = text(row["path"]) else {
                                return failure("verdict \(index) names no repository and path")
                            }
                            verdict = .init(namesake: .init(repository), path: .init(dotted: path), judgement: judgement, job: job.map { Census.Verdict.Job($0) }, reason: reason)

                        case .shape?:
                            guard let kind = Census.Declaration.Kind(rawValue: Swift.String(row["kind"])), let shape = text(row["shape"]) else {
                                return failure("verdict \(index) names no kind and shape")
                            }
                            verdict = .init(shape: kind, text: shape, judgement: judgement, job: job.map { Census.Verdict.Job($0) }, reason: reason)

                        case nil:
                            return failure("verdict \(index) names no report")
                        }
                        if let refusal = Census.Verdict.refusal(of: verdict) { return failure("verdict \(index): \(refusal)") }
                        verdicts.append(verdict)
                    }
                    guard !verdicts.isEmpty else { return failure("verdicts names none") }
                    do throws(Census.MCP.Fault) {
                        let count = try await judge(verdicts)
                        return ModelContextProtocol.Tool.Call.Result(value: .object([("stated", .number(count))]), layout: .indented)
                    } catch {
                        return failure(error.answer(writing: "census's verdicts"))
                    }
                }
            )
        }
    }

    extension Census.MCP {
        static func tool(
            _ name: Swift.String,
            _ description: Swift.String,
            _ properties: [(Swift.String, JSON)],
            calling: @escaping @Sendable (JSON) throws(Refusal) -> Census.Pages.Call
        ) -> @Sendable (Census.Pages) -> MCP.Server.Tool {
            { pages in
                MCP.Server.Tool.init(
                    name: name,
                    description: description,
                    input: .object([("type", "object"), ("properties", .object(properties))]),
                    environment: true ? .unmodified : .modified,
                    call: { given in
                        var arguments = given
                        if let asked = Self.text(given["repository"]), let held = try? await pages.placement(owner: nil, repository: nil) {
                            let current = Census.Placement.renames(of: held)
                            let known = Swift.Set(held.map { $0.repository.description.lowercased() })
                            if !known.contains(asked.lowercased()), let found = current[asked.lowercased()], let members = given.object {
                                arguments = .object(members.map { $0.key == "repository" ? ($0.key, JSON.string(found.underlying)) : ($0.key, $0.value) })
                            }
                        }
                        let call: Census.Pages.Call
                        do throws(Refusal) {
                            call = try calling(arguments)
                        } catch {
                            switch error {
                            case .unreadable(let reason): return failure(reason)
                            }
                        }
                        do {
                            return ModelContextProtocol.Tool.Call.Result(
                                value: try await Self.answer(call, from: pages),
                                layout: .indented
                            )
                        } catch Census.Absence.notFound {
                            return failure("not held by the census")
                        } catch {
                            return failure("the census could not be read just now; try again")
                        }
                    }
                )
            }
        }

        public static func answer(_ call: Census.Pages.Call, from pages: Census.Pages) async throws(Census.Absence) -> JSON {
            switch call {
            case .worklist(let application):
                if let repository = application.input.repository {
                    JSON(
                        try await pages.worklist(run: application.input.run, repository: repository),
                        checks: try await pages.checks(repository: repository, kind: nil, state: nil),
                        lint: try await pages.lint(repository: repository, tool: nil),
                        placement: try await Census.Pages.placed(repository, in: pages)
                    )
                } else {
                    JSON(try await pages.worklist(run: application.input.run, repository: nil))
                }

            case .findings(let application):
                JSON(findings: try await pages.findings(run: application.input.run, rule: application.input.rule))

            case .runs: JSON(runs: try await pages.runs())

            case .catalogue(let application):
                JSON(catalogue: try await pages.catalogue(stated: application.input.stated, name: application.input.name))

            case .entry(let application):
                JSON(try await pages.entry(repository: application.input.repository))

            case .status: JSON(status: try await pages.status())

            case .checks(let application):
                JSON(
                    checks: try await pages.checks(
                        repository: application.input.repository,
                        kind: application.input.kind,
                        state: application.input.state
                    )
                )

            case .lint(let application):
                JSON(lint: try await pages.lint(repository: application.input.repository, tool: application.input.tool))

            case .rules(let application):
                JSON(
                    rules: try await pages.rules(
                        repository: application.input.repository,
                        tool: application.input.tool,
                        rule: application.input.rule
                    )
                )

            case .sweeps(let application):
                JSON(sweeps: try await pages.sweeps(kind: application.input.kind, sweep: application.input.sweep, limit: application.input.limit))

            case .plans: JSON(plans: try await pages.plans())

            case .harness(let application):
                JSON(harness: try await pages.harness(repository: application.input.repository, tool: application.input.tool))

            case .loosenings(let application):
                JSON(loosenings: try await pages.loosenings(repository: application.input.repository))

            case .counts(let application):
                JSON(allocations: try await pages.counts(repository: application.input.repository))

            case .ready(let application):
                JSON(ready: try await pages.ready(repository: application.input.repository))

            case .traits(let application):
                JSON(traits: try await pages.traits(run: application.input.run, repository: application.input.repository))

            case .burden(let application):
                JSON(burdens: try await pages.burden(run: application.input.run, repository: application.input.repository))

            case .results(let application):
                JSON(results: try await pages.results(repository: application.input.repository, kind: application.input.kind, limit: application.input.limit))

            case .days(let application):
                JSON(days: try await pages.days(repository: application.input.repository, kind: application.input.kind))

            case .placement(let application):
                JSON(placement: try await pages.placement(owner: application.input.owner, repository: application.input.repository))

            case .thinning(let application):
                JSON(thinning: try await pages.thinning(run: application.input.run, repository: application.input.repository))

            case .shapes(let application):
                JSON(shapes: try await pages.shapes(run: application.input.run, repository: application.input.repository))

            case .locks(let application):
                JSON(locks: try await pages.locks(run: application.input.run, repository: application.input.repository))

            case .namesakes(let application):
                JSON(namesakes: try await pages.namesakes(run: application.input.run, atom: application.input.atom))

            case .settled(let application):
                JSON(settled: try await pages.settled(run: application.input.run, repository: application.input.repository))

            case .roles(let application):
                JSON(roles: try await pages.roles(run: application.input.run, role: application.input.role))

            case .symbols(let application):
                JSON(try await pages.symbols(repository: application.input.repository))

            case .coverage(let application):
                JSON(try await pages.coverage(repository: application.input.repository))

            case .conformances(let application):
                JSON(try await pages.conformances(repository: application.input.repository))

            case .unused(let application):
                JSON(try await pages.unused(repository: application.input.repository))
            }
        }

        static func failure(_ text: Swift.String) -> ModelContextProtocol.Tool.Call.Result {
            ModelContextProtocol.Tool.Call.Result(value: .object([("error", .string(text))]), outcome: .failed, layout: .indented)
        }

        static func run(_ arguments: JSON) throws(Refusal) -> Census.Run.ID? {
            guard !arguments["run"].isNull else { return nil }
            guard let number = Swift.Int(arguments["run"]), number > 0 else { throw .unreadable("run is no run number") }
            return Census.Run.ID(number)
        }

        static func word<Word: Swift.RawRepresentable<Swift.String> & Swift.CaseIterable>(
            _ arguments: JSON,
            _ name: Swift.String,
            as word: Word.Type
        ) throws(Refusal) -> Word? {
            guard let text = Self.text(arguments[name]) else { return nil }
            guard let found = Word(rawValue: text) else { throw .unreadable("\(name) \(text) is none of \(Word.allCases.map(\.rawValue).joined(separator: ", "))") }
            return found
        }

        static func text(_ json: JSON) -> Swift.String? {
            let text = Swift.String(json)
            return text.isEmpty ? nil : text
        }
    }
#endif
