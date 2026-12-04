#if Reader
    internal import GitHub

    extension GitHub.Repository.Slug {
        // swift-linter:disable:next raw concept
        // REASON: a remote as git remote get-url prints it: a file URL or a bare absolute path, which is no GitHub remote and which GitHub.Repository.Slug.init?(remote:) rightly refuses.
        /// The repository a mirror on this machine stands for: the last two segments of a `file://` URL or of an
        /// absolute path, `…/owner/name` with an optional `.git`. A remote on github.com is read by swift-github-standard's
        /// `init?(remote:)`; this is the census's own reading of a cache whose `--remote` names a directory of mirrors
        /// laid out as GitHub lays out repositories. A remote on any other host names none.
        init?(mirror remote: some Swift.StringProtocol) {
            var text = Swift.Substring(remote)
            if text.hasPrefix("file://") { text = text.dropFirst("file://".count) }
            guard text.hasPrefix("/") else { return nil }
            while text.hasSuffix("/") { text = text.dropLast() }
            if text.hasSuffix(".git") { text = text.dropLast(4) }
            let parts = text.split(separator: "/")
            guard parts.count >= 2 else { return nil }
            self.init(parts.suffix(2).joined(separator: "/"))
        }

        /// The repository a clone's origin names: the one on github.com, or else the one a local mirror stands for.
        init?(origin remote: some Swift.StringProtocol) {
            guard let slug = Self(remote: remote) ?? Self(mirror: remote) else { return nil }
            self = slug
        }
    }
#endif
