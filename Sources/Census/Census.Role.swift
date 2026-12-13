public import Tagged

extension Census {
    public struct Role: Hashable, Sendable {
        public let holder: Census.Repository.ID
        public let `class`: Census.Repository.Class
        public let description: String?
        public let stated: String?
        public let others: [Other]

        public init(
            holder: Census.Repository.ID,
            class: Census.Repository.Class,
            description: String? = nil,
            stated: String? = nil,
            others: [Other] = []
        ) {
            self.holder = holder
            self.class = `class`
            self.description = description
            self.stated = stated
            self.others = others
        }
    }
}

extension Census.Role {
    public var name: String { String(name: self) }

    public init(_ role: Self, others: [Other]) {
        self.init(holder: role.holder, class: role.class, description: role.description, stated: role.stated, others: others)
    }

    public static func assembled(_ holders: [Self], others: [(holder: Census.Repository.ID, other: Other)]) -> [Self] {
        var found: [Census.Repository.ID: [Other]] = [:]
        for entry in others { found[entry.holder, default: []].append(entry.other) }
        func precedes(_ left: [String], _ right: [String]) -> Bool {
            for (x, y) in zip(left, right) where x != y { return x.utf8.lexicographicallyPrecedes(y.utf8) }
            return false
        }
        return
            holders
            .map { role in
                Self(
                    role,
                    others: (found[role.holder] ?? []).sorted {
                        precedes([$0.repository.underlying, $0.path.description], [$1.repository.underlying, $1.path.description])
                    }
                )
            }
            .sorted { precedes([$0.name, $0.holder.underlying], [$1.name, $1.holder.underlying]) }
    }

    public func answers(_ asked: String) -> Bool { Self.answers(self, asked) }

    public func states(_ asked: String) -> Bool { Self.states(self, asked) }

    static func answers(_ role: Self, _ asked: String) -> Bool {
        Self.holds(role.name + " " + (role.stated ?? "") + " " + (role.description ?? ""), asked)
    }

    static func states(_ role: Self, _ asked: String) -> Bool {
        role.stated.map { Self.holds($0, asked) } ?? false
    }

    static func holds(_ held: String, _ asked: String) -> Bool {
        let text = held.lowercased()
        return asked.lowercased().split(whereSeparator: \.isWhitespace).allSatisfy { word in
            var forms = [String(word)]
            if word.hasSuffix("es") { forms.append(String(word.dropLast(2))) }
            if word.hasSuffix("s") { forms.append(String(word.dropLast())) }
            return forms.contains { !$0.isEmpty && text.contains($0) }
        }
    }

    public static func filtered(
        _ roles: [Self],
        hiding hidden: (Census.Repository.ID) -> Bool,
        role asked: String? = nil
    ) -> [Self] {
        let shown = roles.filter { !hidden($0.holder) }.map { role in Self(role, others: role.others.filter { !hidden($0.repository) }) }
        guard let asked, !asked.split(whereSeparator: \.isWhitespace).isEmpty else { return shown }
        let lowered = asked.lowercased()
        func rank(_ role: Self) -> Int { role.states(asked) ? 0 : role.name == lowered ? 1 : role.name.contains(lowered) ? 2 : 3 }
        let answering = shown.filter { $0.answers(asked) }
        return (0...3).flatMap { place in answering.filter { rank($0) == place } }
    }
}

extension String {
    init(name role: Census.Role) {
        self = role.holder.underlying.split(separator: "/").last.map(String.init) ?? role.holder.underlying
    }
}
