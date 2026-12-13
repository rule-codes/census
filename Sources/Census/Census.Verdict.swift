public import Tagged

extension Census {
    public struct Verdict: Hashable, Sendable {
        public let report: Report
        public let key: String
        public let judgement: Judgement
        public let job: Census.Verdict.Job?
        public let reason: String

        public init(report: Report, key: String, judgement: Judgement, job: Census.Verdict.Job? = nil, reason: String) {
            self.report = report
            self.key = key
            self.judgement = judgement
            self.job = job
            self.reason = reason
        }
    }
}

extension Census.Verdict {
    public typealias Job = Tagged<Census.Verdict, Int>
}

extension Census.Verdict {
    public init(namesake repository: Census.Repository.ID, path: Census.Declaration.Path, judgement: Judgement, job: Census.Verdict.Job? = nil, reason: String) {
        self.init(report: .namesake, key: Self.key(namesake: repository, path: path), judgement: judgement, job: job, reason: reason)
    }

    public init(shape kind: Census.Declaration.Kind, text: String, judgement: Judgement, job: Census.Verdict.Job? = nil, reason: String) {
        self.init(report: .shape, key: Self.key(shape: kind, text: text), judgement: judgement, job: job, reason: reason)
    }

    public static func key(namesake repository: Census.Repository.ID, path: Census.Declaration.Path) -> String {
        repository.underlying.lowercased() + " " + path.description
    }

    public static func key(shape kind: Census.Declaration.Kind, text: String) -> String {
        kind.rawValue + " " + text
    }

    public static func refusal(of verdict: Self) -> String? {
        if verdict.reason.isEmpty { return "a verdict says why" }
        if verdict.judgement == .duplicate, verdict.job == nil { return "a duplicate names the job that removes it" }
        if verdict.judgement == .different, verdict.job != nil { return "a type that differs in meaning has no job" }
        return nil
    }
}
