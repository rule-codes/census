#if ISO_9075
    import Census
    import Tagged

    extension Census.Pages {
        /// A value read from one run and kept until a later run is stored: what takes seconds to read and changes only
        /// with a run. Concurrent callers for the same run share one in-flight read instead of stampeding the database.
        actor Kept<Value: Swift.Sendable> {
            var held: (run: Census.Run.ID, value: Value)?
            var pending: (run: Census.Run.ID, task: Task<Value, any Error>)?

            init() {}
        }
    }

    extension Census.Pages.Kept {
        /// The value kept of `run`; none when none is kept, or the one kept is of another run.
        func value(of run: Census.Run.ID) -> Value? {
            held.flatMap { $0.run == run ? $0.value : nil }
        }

        /// Keeps `value` as the one of `run`, in place of what was kept.
        func keep(_ value: Value, of run: Census.Run.ID) {
            held = (run, value)
        }

        /// The value of `run`, reading it with `load` at most once at a time across concurrent callers.
        func value(
            of run: Census.Run.ID,
            loading load: @escaping @Sendable () async throws(Census.Absence) -> Value
        ) async throws(Census.Absence) -> Value {
            if let existing = held, existing.run == run { return existing.value }
            let task: Task<Value, any Error>
            if let current = pending, current.run == run {
                task = current.task
            } else {
                let created = Task<Value, any Error> { try await load() }
                pending = (run, created)
                task = created
            }
            do {
                let value = try await task.value
                held = (run, value)
                if pending?.run == run { pending = nil }
                return value
            } catch let error as Census.Absence {
                if pending?.run == run { pending = nil }
                throw error
            } catch {
                if pending?.run == run { pending = nil }
                throw .unreadable
            }
        }
    }

    extension Census.Pages {
        /// A value kept for a short window, with concurrent reads coalesced.
        actor Cached<Value: Swift.Sendable> {
            let ttl: Swift.Duration
            var held: (until: ContinuousClock.Instant, value: Value)?
            var pending: Task<Value, any Error>?

            init(ttl: Swift.Duration) {
                self.ttl = ttl
            }
        }
    }

    extension Census.Pages.Cached {
        /// The kept value while fresh, else loads it once across concurrent callers.
        func value(
            loading load: @escaping @Sendable () async throws(Census.Absence) -> Value
        ) async throws(Census.Absence) -> Value {
            let now = ContinuousClock.now
            if let existing = held, now < existing.until { return existing.value }
            let task: Task<Value, any Error>
            if let current = pending {
                task = current
            } else {
                let created = Task<Value, any Error> { try await load() }
                pending = created
                task = created
            }
            do {
                let value = try await task.value
                held = (ContinuousClock.now.advanced(by: ttl), value)
                pending = nil
                return value
            } catch let error as Census.Absence {
                pending = nil
                throw error
            } catch {
                pending = nil
                throw .unreadable
            }
        }
    }
#endif
