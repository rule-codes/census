public import Cardinal
public import Time

extension Census.Sweep {
    public struct Job: Hashable, Sendable {
        public let name: String
        public let part: String?
        public let tested: Cardinal?
        public let members: Cardinal?
        public let files: Cardinal?
        public let build: Cardinal?
        public let test: Cardinal?
        public let rounds: Cardinal?
        public let seconds: Cardinal?
        public let queued: Time.Instant?
        public let started: Time.Instant?
        public let completed: Time.Instant?
        public let conclusion: String

        public init(
            name: String,
            part: String? = nil,
            tested: Cardinal? = nil,
            members: Cardinal? = nil,
            files: Cardinal? = nil,
            build: Cardinal? = nil,
            test: Cardinal? = nil,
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
            self.build = build
            self.test = test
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
    public var ran: Int64? { Int64(ran: self) }

    public var waited: Int64? { Int64(waited: self) }
}

extension Int64 {
    init?(ran job: Census.Sweep.Job) {
        guard let started = job.started, let completed = job.completed, completed.seconds >= started.seconds else { return nil }
        self = completed.seconds - started.seconds
    }

    init?(waited job: Census.Sweep.Job) {
        guard let queued = job.queued, let started = job.started, started.seconds >= queued.seconds else { return nil }
        self = started.seconds - queued.seconds
    }
}
