#if Refresh
    public import Census
    import Census_Inventory
    import Census_Store
    import ISO_9075_Call_Level_Interface
    import Tagged

    extension Census.Refresh {
        public func planned(_ bytes: [Swift.UInt8]) async throws(Census.Refresh.Failure) -> Census.Sweep.Plan {
            let plan: Census.Sweep.Plan
            do throws(Census.Inventory.Error) {
                plan = try Census.Sweep.Plan(parsing: bytes, organization: source.control)
            } catch {
                throw .document("\(error)")
            }
            if let hidden = plan.repositories.first(where: { hides($0.underlying) }) {
                throw .refused("\(hidden.underlying) is no repository of this census")
            }
            do throws(ISO.`9075`.Error) {
                try await Self.record(plan, on: database)
            } catch {
                throw .database("\(error)")
            }
            say("census: the \(plan.kind) sweep \(plan.run) plans \(plan.parts.count) parts of \(plan.repositories.count) repositories")
            return plan
        }

        static func record<Database: ISO.`9075`.Database>(
            _ plan: Census.Sweep.Plan,
            on database: Database
        ) async throws(ISO.`9075`.Error) {
            try await Census.Store(database).record(plan)
        }
    }
#endif
