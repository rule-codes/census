#if HTML
    public import Census
    import Census_Routing
    public import HTML
    import Tagged

    extension Census.HTML {
        public struct Roles: Sendable {
            let summary: Swift.String
            let roles: Table

            public init(_ roles: [Census.Role]) {
                let shared = roles.count { !$0.others.isEmpty }
                summary =
                    Swift.String(roles.count) + " libraries each hold the role they are named for. "
                    + Swift.String(shared) + " of them have a name that another repository declares at the top level too."
                self.roles = Table(
                    heads: ["Library", "Role it holds", "Class", "What it is for", "Also declared by"],
                    rows: roles.map { role in
                        Row(
                            cells: [
                                role.name, role.stated ?? "", role.class.rawValue, role.description ?? "",
                                role.others.map { $0.repository.underlying + " (" + $0.path.description + ")" }.joined(separator: ", "),
                            ],
                            link: (0, Census.Pages.address(entry: role.holder))
                        )
                    }
                )
            }
        }
    }

    extension Census.HTML.Roles: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            roles
        }
    }
#endif
