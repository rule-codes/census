#if HTML
    import Census
    import Census_Routing
    import Git
    import HTML
    import HTML_CSS
    import Tagged

    extension Census.HTML.Interface {
        struct Module: Sendable {
            let name: Swift.String
            let text: Swift.String
        }
    }
#endif
