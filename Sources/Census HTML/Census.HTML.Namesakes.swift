#if HTML
    public import Census
    import Census_API
    public import HTML
    import Tagged

    extension Census.HTML {
        public struct Namesakes: Sendable {
            let summary: Swift.String
            let atoms: Table
            let types: Table

            public init(_ namesakes: [Census.Namesake]) {
                var counts: [(atom: Census.Repository.ID, types: Swift.Int, repositories: Swift.Set<Census.Repository.ID>)] = []
                for entry in namesakes {
                    if let last = counts.indices.last, counts[last].atom == entry.atom {
                        counts[last].types += 1
                        counts[last].repositories.insert(entry.repository)
                    } else {
                        counts.append((entry.atom, 1, [entry.repository]))
                    }
                }
                let declaring = Swift.Set(namesakes.map(\.repository)).count
                summary =
                    Swift.String(namesakes.count) + " types in " + Swift.String(declaring) + " repositories are named for "
                    + Swift.String(counts.count) + " atoms that their package does not take. "
                    + Swift.String(namesakes.count(where: \.sharesShape)) + " of them have the shape of a type of that atom."
                atoms = Table(
                    heads: ["Atom", "Types", "Repositories"],
                    rows: counts.map { entry in
                        Row(
                            cells: [entry.atom.underlying, Swift.String(entry.types), Swift.String(entry.repositories.count)],
                            link: (0, Census.Pages.address(namesakes: entry.atom))
                        )
                    },
                    numbers: [1, 2]
                )
                types = Table(
                    heads: ["Atom", "Repository", "Type", "Kind", "Same shape"],
                    rows: namesakes.map { entry in
                        Row(
                            cells: [entry.atom.underlying, entry.repository.underlying, entry.path.description, entry.kind.rawValue, entry.sharesShape ? "yes" : ""],
                            link: (1, Census.Pages.address(worklist: entry.repository))
                        )
                    }
                )
            }
        }
    }

    extension Census.HTML.Namesakes: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            HTML.h2 { "By atom" }
            atoms
            HTML.h2 { "Types" }
            types
        }
    }
#endif
