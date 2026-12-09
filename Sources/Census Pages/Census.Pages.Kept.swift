#if ISO_9075
    import Census

    extension Census.Pages {
        /// A value derived from one revision of the store and kept until that revision changes. Concurrent callers
        /// for the same key share one in-flight read without splitting actor state across an `await`.
        actor Kept<Key: Swift.Hashable & Swift.Sendable, Value: Swift.Sendable> {
            var held: (key: Key, value: Value)?
            var pending: (key: Key, task: Task<Value, any Swift.Error>)?

            init() {}
        }
    }

    extension Census.Pages.Kept {
        /// The kept value for `key`, or the single in-flight task loading it.
        func current(
            for key: Key,
            loading load: @escaping @Sendable () async throws(Census.Absence) -> Value
        ) -> (value: Value?, task: Task<Value, any Swift.Error>?) {
            if let existing = held, existing.key == key { return (existing.value, nil) }
            if let running = pending, running.key == key { return (nil, running.task) }
            let created = Task<Value, any Swift.Error> { try await load() }
            pending = (key, created)
            return (nil, created)
        }

        /// Stores `value` for `key` and clears its pending slot.
        func record(_ value: Value, for key: Key) {
            held = (key, value)
            if pending?.key == key { pending = nil }
        }

        /// Clears the pending slot for `key` after a failed read.
        func clear(for key: Key) {
            if pending?.key == key { pending = nil }
        }

        /// The value of `key`, reading it with `load` at most once at a time across concurrent callers.
        nonisolated func value(
            of key: Key,
            loading load: @escaping @Sendable () async throws(Census.Absence) -> Value
        ) async throws(Census.Absence) -> Value {
            let state = await current(for: key, loading: load)
            if let existing = state.value { return existing }
            guard let task = state.task else { throw .unreadable }
            do {
                let value = try await task.value
                await record(value, for: key)
                return value
            } catch let error as Census.Absence {
                await clear(for: key)
                throw error
            } catch {
                await clear(for: key)
                throw .unreadable
            }
        }
    }
#endif
