#if Reader && Store && Rules
    import Census
    import GitHub
    import Package_Manager_Model
    import Tagged
    import Testing
    import Text
    import Version

    @testable import Census_Reader

    @Suite struct `Census.Revision.Metadata+YAML Tests` {
        @Test func `a control organization names whose repositories census places, organizations and accounts apart`() throws {
            let text = "layer: control\nplaces:\n  organizations:\n    - invented\n    - other\n  accounts:\n    - someone\n"
            #expect(try Census.Placement.Owners(yaml: text) == .init(organizations: ["invented", "other"], accounts: ["someone"]))
            #expect(try Census.Placement.Owners(yaml: "layer: control\n") == .init(organizations: [], accounts: []))
            #expect(throws: Census.Reader.Error.self) { try Census.Placement.Owners(yaml: "places: [invented]") }
            #expect(throws: Census.Reader.Error.self) { try Census.Placement.Owners(yaml: "places: {members: [invented]}") }
        }

        @Test func `an organization's repository states its layer`() {
            #expect(Census.Revision.Metadata(yaml: "{layer: atoms}") == .init(layer: .atoms))
            #expect(Census.Revision.Metadata(yaml: "{layer: control, class: none}") == .init(layer: .control, class: Census.Repository.Class.none))
        }

        @Test func `a repository states its own layer, with its class or without`() {
            #expect(Census.Revision.Metadata(yaml: "layer: standards\n") == .init(layer: .standards))
            #expect(Census.Revision.Metadata(yaml: "{layer: molecules, class: library}") == .init(layer: .molecules, class: .library))
            #expect(
                Census.Revision.Metadata(yaml: "{layer: atoms, class: pre-institute, destination: rule-codes}")
                    == .init(layer: .atoms, class: .preInstitute(destination: "rule-codes"))
            )
        }

        @Test(arguments: Census.Repository.Word.allCases.filter { $0 != .preInstitute })
        func `a repository states its class`(_ name: Census.Repository.Word) {
            #expect(Census.Revision.Metadata(yaml: "{class: \(name.rawValue)}") == .init(class: Census.Repository.Class(name)))
        }

        @Test func `a pre-Institute library states where it is going`() {
            #expect(
                Census.Revision.Metadata(yaml: "{class: pre-institute, destination: swift-molecules}")
                    == .init(class: .preInstitute(destination: "swift-molecules"))
            )
        }

        @Test func `metadata without either key states nothing, whatever else it holds`() {
            #expect(Census.Revision.Metadata(yaml: #"{description: "invented", topics: [alpha, beta]}"#) == .init())
            #expect(Census.Revision.Metadata(yaml: "{}") == .init())
        }

        @Test(arguments: [
            "{layer: nucleons}", "{class: library-ish}", "{class: pre-institute}", "{class: product, destination: swift-atoms}",
            "{destination: swift-atoms}", "{class: [product]}", "[layer, atoms]", "{layer: atoms",
        ])
        func `metadata that is not what it should be is unread, with why, and states nothing`(_ text: String) {
            let metadata = Census.Revision.Metadata(yaml: text)
            #expect(metadata.unread != nil)
            #expect(metadata.layer == nil)
            #expect(metadata.class == nil)
        }

        /// Every `.github/metadata.yaml` of the fleet is block style.
        @Test func `block style is read as flow style is`() {
            #expect(Census.Revision.Metadata(yaml: "class: product\n") == .init(class: .product))
            #expect(Census.Revision.Metadata(yaml: "layer: atoms\n") == .init(layer: .atoms))
            let text = """
                # invented
                description: "An invented package"
                topics:
                  - alpha
                  - beta
                class: pre-institute
                destination: swift-molecules
                platforms:
                  linux: false

                """
            #expect(Census.Revision.Metadata(yaml: text) == .init(class: .preInstitute(destination: "swift-molecules")))
        }

        @Test func `a repository states the organizations it governs, as a list`() {
            #expect(
                Census.Revision.Metadata(yaml: "{layer: control, governs: [swift-atoms, swift-molecules]}")
                    == .init(layer: .control, governs: ["swift-atoms", "swift-molecules"])
            )
            #expect(
                Census.Revision.Metadata(yaml: "layer: control\ngoverns:\n  - swift-atoms\n  - swift-molecules\n")
                    == .init(layer: .control, governs: ["swift-atoms", "swift-molecules"])
            )
            #expect(Census.Revision.Metadata(yaml: "{governs: []}") == .init())
        }

        @Test(arguments: ["{layer: control, governs: swift-atoms}", "{governs: [[swift-atoms]]}", "{governs: {swift-atoms: yes}}", #"{governs: [""]}"#])
        func `a governs that holds no list of organizations leaves the metadata unread`(_ text: String) {
            let metadata = Census.Revision.Metadata(yaml: text)
            #expect(metadata.unread != nil)
            #expect(metadata.layer == nil)
            #expect(metadata.governs == [])
        }
    }
#endif
