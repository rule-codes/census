#if IETF_RFC_9110
    public import Census
    import Census_Routing
    public import HTTP
    import HTTP_Router
    import IETF_RFC_9110
    public import HTTP_Router_Interface

    extension Census.Pages.Worklist: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            Census.Pages.Parameter.run
            Census.Pages.Copies.Worklist()
        }
    }

    extension Census.Pages.Findings: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/findings.json"
            Census.Pages.Parameter.run
            Census.Pages.Parameter.rule
        }
    }

    extension Census.Pages.Runs: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/runs.json"
        }
    }

    extension Census.Pages.Checks: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/checks.json"
            Census.Pages.Parameter.repository()
            Census.Pages.Parameter.kind
            Census.Pages.Parameter.state
        }
    }

    extension Census.Pages.Lint: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/lint.json"
            Census.Pages.Parameter.repository()
            Census.Pages.Parameter.tool
        }
    }

    extension Census.Pages.Rules: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/rules.json"
            Census.Pages.Parameter.repository()
            Census.Pages.Parameter.tool
            Census.Pages.Parameter.text("rule")
        }
    }

    extension Census.Pages.Sweeps: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/sweeps.json"
            Census.Pages.Parameter.kind
            Census.Pages.Parameter.sweep
            Census.Pages.Parameter.limit
        }
    }

    extension Census.Pages.Harness: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/harness.json"
            Census.Pages.Parameter.repository()
            Census.Pages.Parameter.text("tool")
        }
    }

    extension Census.Pages.Loosenings: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/loosenings.json"
            Census.Pages.Parameter.repository()
        }
    }

    extension Census.Pages.Traits: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/traits.json"
            Census.Pages.Parameter.run
            Census.Pages.Parameter.required
        }
    }

    extension Census.Pages.Burden: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/burden.json"
            Census.Pages.Parameter.run
            Census.Pages.Parameter.repository()
        }
    }

    extension Census.Pages.Counts: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/counts.json"
            Census.Pages.Parameter.repository()
        }
    }

    extension Census.Pages.Ready: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/ready.json"
            Census.Pages.Parameter.repository()
        }
    }

    extension Census.Pages.Results: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/results.json"
            Census.Pages.Parameter.required
            Census.Pages.Parameter.kind
            Census.Pages.Parameter.limit
        }
    }

    extension Census.Pages.Days: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/days.json"
            Census.Pages.Parameter.required
            Census.Pages.Parameter.kind
        }
    }

    extension Census.Pages.Placement: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/placement.json"
            Census.Pages.Parameter.owner
            Census.Pages.Parameter.repository()
        }
    }

    extension Census.Pages.Thinning: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/thinning.json"
            Census.Pages.Parameter.run
            Census.Pages.Parameter.repository()
        }
    }

    extension Census.Pages.Shapes: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/shapes.json"
            Census.Pages.Parameter.run
            Census.Pages.Parameter.repository()
        }
    }

    extension Census.Pages.Locks: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/locks.json"
            Census.Pages.Parameter.run
            Census.Pages.Parameter.repository()
        }
    }

    extension Census.Pages.Namesakes: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/namesakes.json"
            Census.Pages.Parameter.run
            Census.Pages.Parameter.repository("atom")
        }
    }

    extension Census.Pages.Settled: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/settled.json"
            Census.Pages.Parameter.run
            Census.Pages.Parameter.repository()
        }
    }

    extension Census.Pages.Roles: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "repositories/roles.json"
            Census.Pages.Parameter.run
            Census.Pages.Parameter.text("role")
        }
    }

    extension Census.Pages.Catalogue: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "packages.json"
            Census.Pages.Parameter.stated
            Census.Pages.Parameter.text("name")
        }
    }

    extension Census.Pages.Entry: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "packages"
            Census.Repository.Segments(ending: ".json")
        }
    }

    extension Census.Pages.Status: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "packages/status.json"
        }
    }

    extension Census.Pages.Symbols: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "packages"
            Census.Repository.Segments()
            "interface.json"
        }
    }

    extension Census.Pages.Coverage: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "packages"
            Census.Repository.Segments()
            "coverage.json"
        }
    }

    extension Census.Pages.Conformances: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "packages"
            Census.Repository.Segments()
            "conformances.json"
        }
    }

    extension Census.Pages.Unused: HTTP.Routed {
        public static var route: HTTP.Route<Input> {
            .get
            "packages"
            Census.Repository.Segments()
            "unused.json"
        }
    }
#endif
