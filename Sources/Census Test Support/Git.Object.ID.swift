#if Store && Rules
    public import Git
    import Tagged

    extension Git.Object.ID {
        /// An invented commit: `number` in hexadecimal, padded to an object ID's forty digits.
        public static func invented(_ number: UInt) -> Self {
            let digits = String(number, radix: 16)
            guard let id = Self(rawValue: String(repeating: "0", count: max(0, 40 - digits.count)) + digits) else {
                preconditionFailure("forty hexadecimal digits are an object ID")
            }
            return id
        }
    }
#endif
