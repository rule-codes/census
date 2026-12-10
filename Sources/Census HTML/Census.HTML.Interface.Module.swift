#if HTML
    import Census
    import Census_API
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
