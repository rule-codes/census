public import Tagged

extension Census {
    public struct Shape: Hashable, Sendable {
        public let kind: Census.Declaration.Kind
        public let text: String
        public let types: [Bearer]
        public let verdict: Census.Verdict?

        public init(kind: Census.Declaration.Kind, text: String, types: [Bearer], verdict: Census.Verdict? = nil) {
            self.verdict = verdict
            self.kind = kind
            self.text = text
            self.types = types
        }
    }
}

extension Census.Shape {
    public struct Bearer: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let path: Census.Declaration.Path

        public init(repository: Census.Repository.ID, path: Census.Declaration.Path) {
            self.repository = repository
            self.path = path
        }
    }

    public struct Report: Hashable, Sendable {
        public let shapes: [Census.Shape]
        public let unread: [Census.Repository.ID]

        public init(shapes: [Census.Shape], unread: [Census.Repository.ID]) {
            self.shapes = shapes
            self.unread = unread
        }
    }
}

extension Census.Shape {
    public static func text(of declaration: Census.Declaration, members: [Census.Member]) -> String {
        let own = members.filter { !$0.isStatic && !$0.isInExtension }
        switch declaration.kind {
        case .struct:
            let types = own.filter { $0.isStored && ($0.kind == .var || $0.kind == .let) }
                .map { written($0.result, generics: declaration.generics) }
            return types.count < 2 || types.contains("") ? "" : types.joined(separator: ", ")

        case .enum:
            let names = own.filter { $0.kind == .case }.map(\.name)
                .sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
            return names.count < 2 ? "" : names.joined(separator: ", ")

        default:
            return ""
        }
    }

    public static func written(_ type: String, generics: [String]) -> String {
        var result = ""
        var word = ""
        func flush() {
            if let index = generics.firstIndex(of: word) {
                result += "$\(index)"
            } else if word != "Swift" {
                result += word
            }
            word = ""
        }
        for character in type {
            if character.isLetter || character.isNumber || character == "_" {
                word.append(character)
            } else {
                let wasSwift = word == "Swift"
                flush()
                if character.isWhitespace { continue }
                if character == ".", wasSwift { continue }
                result.append(character)
            }
        }
        flush()
        return result
    }

    public struct Row: Hashable, Sendable {
        public let kind: Census.Declaration.Kind
        public let text: String
        public let bearer: Bearer

        public init(kind: Census.Declaration.Kind, text: String, bearer: Bearer) {
            self.kind = kind
            self.text = text
            self.bearer = bearer
        }
    }

    public struct Rows: Hashable, Sendable {
        public let rows: [Row]
        public let unread: [Census.Repository.ID]

        public init(rows: [Row], unread: [Census.Repository.ID]) {
            self.rows = rows
            self.unread = unread
        }

        public func report(hiding hidden: (Census.Repository.ID) -> Bool, repository: Census.Repository.ID? = nil) -> Report {
            .init(
                shapes: Census.Shape.filtered(Census.Shape.grouped(rows, hiding: hidden), repository: repository),
                unread: unread.filter { !hidden($0) }.sorted { $0.underlying.utf8.lexicographicallyPrecedes($1.underlying.utf8) }
            )
        }
    }

    public static func grouped(
        _ rows: [Row],
        hiding hidden: (Census.Repository.ID) -> Bool
    ) -> [Census.Shape] {
        struct Key: Hashable {
            let kind: Census.Declaration.Kind
            let text: String
        }
        func precedes(_ left: String, _ right: String) -> Bool { left.utf8.lexicographicallyPrecedes(right.utf8) }
        var groups: [Key: Swift.Set<Bearer>] = [:]
        for row in rows where !hidden(row.bearer.repository) {
            groups[Key(kind: row.kind, text: row.text), default: []].insert(row.bearer)
        }
        return groups.compactMap { key, bearers -> Census.Shape? in
            guard Swift.Set(bearers.map(\.repository)).count > 1 else { return nil }
            guard Swift.Set(bearers.map { $0.path.description }).count > 1 else { return nil }
            let types = bearers.sorted {
                $0.repository == $1.repository
                    ? precedes($0.path.description, $1.path.description)
                    : precedes($0.repository.underlying, $1.repository.underlying)
            }
            return .init(kind: key.kind, text: key.text, types: types)
        }
        .sorted {
            if $0.types.count != $1.types.count { return $0.types.count > $1.types.count }
            if $0.kind != $1.kind { return precedes($0.kind.rawValue, $1.kind.rawValue) }
            return precedes($0.text, $1.text)
        }
    }

    public static func judged(_ shapes: [Census.Shape], by verdicts: [Census.Verdict]) -> [Census.Shape] {
        var held: [String: Census.Verdict] = [:]
        for verdict in verdicts where verdict.report == .shape { held[verdict.key] = verdict }
        return shapes.map { shape in
            .init(kind: shape.kind, text: shape.text, types: shape.types, verdict: held[Census.Verdict.key(shape: shape.kind, text: shape.text)])
        }
    }

    public static func filtered(
        _ shapes: [Census.Shape],
        repository: Census.Repository.ID?
    ) -> [Census.Shape] {
        guard let lowered = repository?.underlying.lowercased() else { return shapes }
        return shapes.filter { $0.types.contains { $0.repository.underlying.lowercased() == lowered } }
    }
}
