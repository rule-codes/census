#if MCP
    import Census

    extension Census.MCP {
        enum Refusal: Swift.Error {
            case unreadable(Swift.String)
        }
    }
#endif
