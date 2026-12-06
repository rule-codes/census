#if Refresh
    import Census

    extension Census.Refresh {
        /// A span of a clock, counted from when it is made: whether it has passed, how long since it began, and a wait
        /// for its end.
        struct Deadline: Sendable {
            let passed: @Sendable () -> Swift.Bool
            let elapsed: @Sendable () -> Swift.Duration
            /// Waits for the end; true when it came, false when the waiting task was cancelled first.
            let reached: @Sendable () async -> Swift.Bool

            init<Measure: Clock<Swift.Duration>>(_ span: Swift.Duration, on clock: Measure) {
                let start = clock.now
                let end = start.advanced(by: span)
                passed = { clock.now >= end }
                elapsed = { start.duration(to: clock.now) }
                reached = {
                    do {
                        try await clock.sleep(until: end, tolerance: nil)
                        return true
                    } catch {
                        return false
                    }
                }
            }
        }
    }
#endif
