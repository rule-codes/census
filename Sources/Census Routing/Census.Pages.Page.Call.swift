#if IETF_RFC_9110
    public import Census
    import Operation

    extension Census.Pages.Page {
        public var call: Census.Pages.Call {
            switch self {
            case .worklist(let run): .worklist(.init(run: run, repository: nil))
            case .repository(let repository, let run): .worklist(.init(run: run, repository: repository))
            case .findings(let run, let rule): .findings(.init(run: run, rule: rule))
            case .runs: .runs(.init())
            case .checks(let repository, let kind, let state): .checks(.init(repository: repository, kind: kind, state: state))
            case .lint(let repository, let tool): .lint(.init(repository: repository, tool: tool))
            case .rules(let repository, let tool, let rule): .rules(.init(repository: repository, tool: tool, rule: rule))
            case .sweeps(let kind, let sweep, let limit): .sweeps(.init(kind: kind, sweep: sweep, limit: limit))
            case .harness(let repository, let tool): .harness(.init(repository: repository, tool: tool))
            case .loosenings(let repository): .loosenings(.init(repository: repository))
            case .traits(let repository, let run): .traits(.init(run: run, repository: repository))
            case .burden(let repository, let run): .burden(.init(run: run, repository: repository))
            case .counts(let repository): .counts(.init(repository: repository))
            case .ready(let repository): .ready(.init(repository: repository))
            case .results(let repository, let kind, let limit): .results(.init(repository: repository, kind: kind, limit: limit))
            case .days(let repository, let kind): .days(.init(repository: repository, kind: kind))
            case .placement(let owner): .placement(.init(owner: owner, repository: nil))
            case .thinning(let run, let repository): .thinning(.init(run: run, repository: repository))
            case .shapes(let run, let repository): .shapes(.init(run: run, repository: repository))
            case .locks(let run, let repository): .locks(.init(run: run, repository: repository))
            case .namesakes(let run, let atom): .namesakes(.init(run: run, atom: atom))
            case .settled(let run, let repository): .settled(.init(run: run, repository: repository))
            case .roles(let run, let role): .roles(.init(run: run, role: role))
            case .catalogue(let stated, let name, _): .catalogue(.init(stated: stated, name: name))
            case .entry(let repository): .entry(.init(repository: repository))
            case .status: .status(.init())
            case .interface(let repository): .symbols(.init(repository: repository))
            case .coverage(let repository): .coverage(.init(repository: repository))
            case .conformances(let repository): .conformances(.init(repository: repository))
            case .unused(let repository): .unused(.init(repository: repository))
            }
        }
    }

    extension Census.Pages.Page {
        public init?(_ call: Census.Pages.Call, shown: Shown = Shown()) {
            switch call {
            case .worklist(let asked): self = asked.input.repository.map { .repository($0, asked.input.run) } ?? .worklist(asked.input.run)
            case .findings(let asked): self = .findings(asked.input.run, asked.input.rule)
            case .runs: self = .runs
            case .checks(let asked): self = .checks(asked.input.repository, asked.input.kind, asked.input.state)
            case .lint(let asked): self = .lint(asked.input.repository, asked.input.tool)
            case .rules(let asked): self = .rules(asked.input.repository, asked.input.tool, asked.input.rule)
            case .sweeps(let asked): self = .sweeps(asked.input.kind, asked.input.sweep, asked.input.limit)
            case .plans: return nil
            case .harness(let asked): self = .harness(asked.input.repository, asked.input.tool)
            case .loosenings(let asked): self = .loosenings(asked.input.repository)
            case .traits(let asked): self = .traits(asked.input.repository, asked.input.run)
            case .burden(let asked): self = .burden(asked.input.repository, asked.input.run)
            case .counts(let asked): self = .counts(asked.input.repository)
            case .ready(let asked): self = .ready(asked.input.repository)
            case .results(let asked): self = .results(asked.input.repository, asked.input.kind, asked.input.limit)
            case .days(let asked): self = .days(asked.input.repository, asked.input.kind)

            case .placement(let asked):
                guard asked.input.repository == nil else { return nil }
                self = .placement(asked.input.owner)

            case .thinning(let asked): self = .thinning(asked.input.run, asked.input.repository)
            case .shapes(let asked): self = .shapes(asked.input.run, asked.input.repository)
            case .locks(let asked): self = .locks(asked.input.run, asked.input.repository)
            case .namesakes(let asked): self = .namesakes(asked.input.run, asked.input.atom)
            case .settled(let asked): self = .settled(asked.input.run, asked.input.repository)
            case .roles(let asked): self = .roles(asked.input.run, asked.input.role)
            case .catalogue(let asked): self = .catalogue(asked.input.stated, asked.input.name, shown)
            case .entry(let asked): self = .entry(asked.input.repository)
            case .status: self = .status
            case .symbols(let asked): self = .interface(asked.input.repository)
            case .coverage(let asked): self = .coverage(asked.input.repository)
            case .conformances(let asked): self = .conformances(asked.input.repository)
            case .unused(let asked): self = .unused(asked.input.repository)
            }
        }
    }
#endif
