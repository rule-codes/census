#if Refresh
    import Census

    extension Census.Refresh {
        struct Deadline: Sendable {
            let passed: @Sendable () -> Swift.Bool
            let elapsed: @Sendable () -> Swift.Duration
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
