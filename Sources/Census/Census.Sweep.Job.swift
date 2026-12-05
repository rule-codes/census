public import Cardinal
public import Time

extension Census.Sweep {
    /// One job of a sweep's workflow run: when GitHub queued, started and completed it, and for a part of the sweep
    /// what it built and how long its build and tests took.
    public struct Job: Hashable, Sendable {
        /// The job's name, such as `sweep / Part (linux-1)`, or a part's name on a record that names no jobs.
        public let name: String
        /// The part of the sweep it ran, such as `linux-1`; none for a job that is no part.
        public let part: String?
        /// How many repositories it tested, and how many it built.
        public let tested: Cardinal?
        public let members: Cardinal?
        public let files: Cardinal?
        public let buildSeconds: Cardinal?
        public let testSeconds: Cardinal?
        /// How many builds its composition needed.
        public let rounds: Cardinal?
        /// The seconds of the whole part, on the sweeps that build each package alone.
        public let seconds: Cardinal?
        public let queued: Time.Instant?
        public let started: Time.Instant?
        public let completed: Time.Instant?
        /// How GitHub says it ended, such as `success`; empty when unknown.
        public let conclusion: String

        public init(
            name: String,
            part: String? = nil,
            tested: Cardinal? = nil,
            members: Cardinal? = nil,
            files: Cardinal? = nil,
            buildSeconds: Cardinal? = nil,
            testSeconds: Cardinal? = nil,
            rounds: Cardinal? = nil,
            seconds: Cardinal? = nil,
            queued: Time.Instant? = nil,
            started: Time.Instant? = nil,
            completed: Time.Instant? = nil,
            conclusion: String = ""
        ) {
            self.name = name
            self.part = part
            self.tested = tested
            self.members = members
            self.files = files
            self.buildSeconds = buildSeconds
            self.testSeconds = testSeconds
            self.rounds = rounds
            self.seconds = seconds
            self.queued = queued
            self.started = started
            self.completed = completed
            self.conclusion = conclusion
        }
    }
}

extension Census.Sweep.Job {
    /// The seconds it held a runner: from its start to its completion.
    public var runnerSeconds: Int64? {
        guard let started, let completed, completed.seconds >= started.seconds else { return nil }
        return completed.seconds - started.seconds
    }

    /// The seconds it waited for a runner: from when it was queued to its start.
    public var waitSeconds: Int64? {
        guard let queued, let started, started.seconds >= queued.seconds else { return nil }
        return started.seconds - queued.seconds
    }
}
