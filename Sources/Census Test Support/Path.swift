#if Store && Rules
    import Path
    import Tagged

    extension Path {
        /// An invented path from text that is known to be one.
        static func invented(_ text: Swift.String) -> Self {
            do throws(Path.Error) {
                return try Path(validating: text)
            } catch {
                preconditionFailure("\(text) is a path: \(error)")
            }
        }
    }
#endif
