#if ISO_9075
    import Census
    import Synchronization
    import Tagged

    extension Census.Pages {
        /// A value read from one run and kept until a later run is stored: what takes seconds to read and changes only
        /// with a run.
        final class Kept<Value: Swift.Sendable>: Swift.Sendable {
            let held = Mutex<(run: Census.Run.ID, value: Value)?>(nil)

            init() {}
        }
    }

    extension Census.Pages.Kept {
        /// The value kept of `run`; none when none is kept, or the one kept is of another run.
        func value(of run: Census.Run.ID) -> Value? {
            held.withLock { kept in kept.flatMap { $0.run == run ? $0.value : nil } }
        }

        /// Keeps `value` as the one of `run`, in place of what was kept.
        func keep(_ value: Value, of run: Census.Run.ID) {
            held.withLock { kept in kept = (run, value) }
        }
    }
#endif
