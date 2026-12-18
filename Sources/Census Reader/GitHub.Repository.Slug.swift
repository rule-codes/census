#if Reader
    internal import GitHub

    extension GitHub.Repository.Slug {
        init?(mirror remote: some Swift.StringProtocol) {
            var text = Swift.Substring(remote)
            if text.hasPrefix("file://") { text = text.dropFirst("file://".count) }
            let drive = text.count >= 3 && text.first?.isLetter == true && text.dropFirst().first == ":"
            guard text.hasPrefix("/") || drive else { return nil }
            while text.hasSuffix("/") || text.hasSuffix("\\") { text = text.dropLast() }
            if text.hasSuffix(".git") { text = text.dropLast(4) }
            let parts = text.split { $0 == "/" || $0 == "\\" }
            guard parts.count >= 2 else { return nil }
            self.init(parts.suffix(2).joined(separator: "/"))
        }

        init?(origin remote: some Swift.StringProtocol) {
            guard let slug = Self(remote: remote) ?? Self(mirror: remote) else { return nil }
            self = slug
        }
    }
#endif
