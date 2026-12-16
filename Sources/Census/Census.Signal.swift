import Cardinal
import Git
import Tagged
import Time

extension Census {
    public enum Signal: String, CaseIterable, Hashable, Sendable {
        case red
        case timeout
        case budget = "test budget"
        case slowdown
        case occasional = "now and then"
    }
}

extension Census.Signal: CustomStringConvertible {
    public var description: String { rawValue }
}

extension Census.Signal {
    public static let limit: Int = 10
    public static let factor: Int = 2
    public static let floor: Int = 30
    public static let window: Int64 = 7 * 24 * 60 * 60
}

extension Census.Signal {
    public static func found(in results: [Census.Result]) -> [Found] {
        let ordered = results.filter { $0.state != .notrun }.sorted { $0.at < $1.at }
        guard let latest = ordered.last else { return [] }
        let repository = latest.repository
        let kind = latest.kind
        var found: [Found] = []
        func say(_ signal: Census.Signal, _ detail: String) {
            found.append(.init(signal: signal, repository: repository, kind: kind, detail: detail))
        }
        switch latest.state {
        case .red where latest.reason == .timeout:
            say(.timeout, latest.detail)

        case .red, .notbuilt:
            say(.red, latest.detail)

        case .green:
            let seconds = latest.testSeconds.map { Int(clamping: $0) }
            if let seconds, seconds > limit {
                say(.budget, "its tests took \(seconds) s, over the budget of \(limit) s")
            }
            let since = latest.at.seconds - window
            let usual = ordered.dropLast()
                .filter { $0.state == .green && $0.at.seconds >= since }
                .compactMap { $0.testSeconds.map { Int(clamping: $0) } }
                .sorted()
            if let seconds, !usual.isEmpty {
                let median = usual[usual.count / 2]
                if seconds >= median * factor, seconds >= median + floor {
                    say(.slowdown, "its tests took \(seconds) s, where they took \(median) s in the seven days before")
                }
            }

        case .excepted, .empty, .offplatform, .notrun:
            break
        }
        var greens: Set<Git.Object.ID> = []
        var reds: Set<Git.Object.ID> = []
        for result in ordered {
            if result.state == .green { greens.insert(result.head) }
            if result.state == .red, result.reason == .test || result.reason == .timeout { reds.insert(result.head) }
        }
        let both = greens.intersection(reds)
        if !both.isEmpty {
            let heads = both.map { Swift.String($0.description.prefix(7)) }.sorted().joined(separator: ", ")
            say(.occasional, "head \(heads) was both green and red: a test fails now and then")
        }
        return found
    }
}
