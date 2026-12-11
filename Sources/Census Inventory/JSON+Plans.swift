#if Inventory
    public import Census
    public import JSON
    import Tagged
    import Time

    extension JSON {
        public init(plans: [Census.Sweep.Plan]) {
            self = .object([("plans", .array(plans.map(JSON.init)))])
        }

        public init(_ plan: Census.Sweep.Plan) {
            self = .object([
                ("kind", .string(plan.kind.description)),
                ("run", .string(plan.run)),
                ("started", .number(Swift.Int(clamping: plan.started.seconds))),
                (
                    "parts",
                    .array(
                        plan.parts.map { part in
                            .object([("id", .string(part.id)), ("tests", .array(part.repositories.map { .string($0.underlying) }))])
                        }
                    )
                ),
            ])
        }
    }
#endif
