#if ISO_9075
    public import Census

    extension Census.Pages {
        public actor Held<Value: Swift.Sendable> {
            let age: Swift.Duration
            let read: @Sendable () async throws(Census.Absence) -> Value
            var kept: (value: Value, at: Swift.ContinuousClock.Instant)?
            var reading: Swift.Task<Swift.Result<Value, Census.Absence>, Swift.Never>?

            public init(for age: Swift.Duration, read: @escaping @Sendable () async throws(Census.Absence) -> Value) {
                self.age = age
                self.read = read
            }
        }
    }

    extension Census.Pages.Held {
        public func value() async throws(Census.Absence) -> Value {
            if let kept, kept.at.duration(to: .now) < age { return kept.value }
            let task = reading ?? start()
            return try await task.value.get()
        }

        func start() -> Swift.Task<Swift.Result<Value, Census.Absence>, Swift.Never> {
            let read = self.read
            let task = Swift.Task { () async -> Swift.Result<Value, Census.Absence> in
                let result: Swift.Result<Value, Census.Absence>
                do throws(Census.Absence) {
                    result = .success(try await read())
                } catch {
                    result = .failure(error)
                }
                self.settle(result)
                return result
            }
            reading = task
            return task
        }

        func settle(_ result: Swift.Result<Value, Census.Absence>) {
            reading = nil
            if case .success(let value) = result { kept = (value, .now) }
        }

        public func forget() {
            kept = nil
        }
    }
#endif
