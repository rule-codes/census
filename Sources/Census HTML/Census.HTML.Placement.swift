#if HTML
    public import Census
    import Census_API
    import GitHub
    public import HTML
    import Tagged

    extension Census.HTML {
        /// Where repositories are held: one row per repository, with its owner, whether it is public, whether it is
        /// archived and the class it states, each linked to the repository's page.
        public struct Placement: Sendable {
            let summary: Swift.String
            let table: Table

            public init(_ placements: [Census.Placement]) {
                summary = "\(placements.count) \(placements.count == 1 ? "repository" : "repositories")."
                table = Table(
                    heads: ["Repository", "Owner", "Visibility", "Archived", "Class"],
                    rows: placements.map { placement in
                        let repository = Census.Repository.ID(placement.repository.description)
                        return Row(
                            cells: [
                                placement.repository.description,
                                placement.repository.owner.underlying,
                                placement.visibility.description,
                                placement.archived ? "archived" : "",
                                Census.HTML.word(placement.class),
                            ],
                            link: (0, Census.Pages.address(worklist: repository))
                        )
                    }
                )
            }
        }
    }

    extension Census.HTML.Placement: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            table
        }
    }

    extension Census.HTML {
        /// A class as the metadata spells it, with its destination when it has one; nothing when none is stated.
        static func word(_ stated: Census.Repository.Class?) -> Swift.String {
            guard let stated else { return "" }
            let word = Census.Repository.Word(stated).description
            return stated.destination.map { "\(word) (\($0.underlying))" } ?? word
        }
    }
#endif
