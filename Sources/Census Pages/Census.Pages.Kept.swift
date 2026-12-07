#if ISO_9075
    import Census
    import Tagged

    extension Census.Pages {
        /// A value read from one run and kept until a later run is stored: what takes seconds to read and changes only
        /// with a run. The actor owns it, so no lock guards it.
        actor Kept<Value: Swift.Sendable> {
            var held: (run: Census.Run.ID, value: Value)?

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
    }
#endif
