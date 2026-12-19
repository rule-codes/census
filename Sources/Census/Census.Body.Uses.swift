public import Tagged

extension Census.Body {
    public struct Uses: Sendable {
        public let named: [Census.Package.ID: Set<Census.Package.ID>]

        public init(_ resolved: [Census.Reference.Resolved]) {
            var named: [Census.Package.ID: Set<Census.Package.ID>] = [:]
            for reference in resolved where reference.package != reference.declaring.package {
                named[reference.package, default: []].insert(reference.declaring.package)
            }
            self.named = named
        }
    }
}

extension Census.Body.Uses {
    public static func highest(of packages: Set<Census.Package.ID>, in uses: Self) -> Census.Package.ID? {
        var best: (package: Census.Package.ID, reached: Int)?
        for package in packages {
            var seen: Set<Census.Package.ID> = []
            var pending = Array(uses.named[package] ?? [])
            while let next = pending.popLast() {
                guard seen.insert(next).inserted else { continue }
                pending += uses.named[next] ?? []
            }
            let reached = packages.subtracting([package]).intersection(seen).count
            if let current = best {
                let higher = reached > current.reached
                let first = reached == current.reached && package.underlying.utf8.lexicographicallyPrecedes(current.package.underlying.utf8)
                guard higher || first else { continue }
            }
            best = (package, reached)
        }
        return best?.package
    }
}
