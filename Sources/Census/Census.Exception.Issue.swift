public import GitHub
import Tagged

extension Census.Exception {
    public struct Issue: Hashable, Sendable {
        public let repository: GitHub.Repository.Slug
        public let number: GitHub.Issue.Number

        public init(repository: GitHub.Repository.Slug, number: GitHub.Issue.Number) {
            self.repository = repository
            self.number = number
        }
    }
}

extension Census.Exception.Issue: LosslessStringConvertible {
    public init?(_ description: String) {
        guard let hash = description.lastIndex(of: "#") else { return nil }
        guard
            let repository = GitHub.Repository.Slug(String(description[..<hash])),
            let number = Int(description[description.index(after: hash)...]),
            number > 0
        else { return nil }
        self.init(repository: repository, number: .init(number))
    }

    public var description: String { "\(repository)#\(number.underlying)" }
}
