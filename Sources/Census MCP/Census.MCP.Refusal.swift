#if MCP
    import Census

    extension Census.MCP {
        /// Why a tool's arguments make no call.
        enum Refusal: Swift.Error {
            case unreadable(Swift.String)
        }
    }
#endif
