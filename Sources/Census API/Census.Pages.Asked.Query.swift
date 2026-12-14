#if IETF_RFC_9110
    import Census
    import Tagged
    import WHATWG_URL_Form_Encoding

    extension Census.Pages.Asked {
        struct Query {
            let values: [Swift.String: Swift.String]

            init(_ text: Swift.String) {
                var values: [Swift.String: Swift.String] = [:]
                for (name, value) in WHATWG.Form_URL_Encoded.parse(text) {
                    values[name] = value
                }
                self.values = values
            }

            func text(_ name: Swift.String) -> Swift.String? {
                values[name].flatMap { $0.isEmpty ? nil : $0 }
            }

            func repository(_ name: Swift.String = "repository") -> Census.Repository.ID? {
                text(name).map { Census.Repository.ID($0) }
            }

            func word<Value: Swift.RawRepresentable>(_ name: Swift.String, of _: Value.Type) -> Value?? where Value.RawValue == Swift.String {
                guard let text = text(name) else { return .some(nil) }
                return Value(rawValue: text).map { .some($0) }
            }

            func number(_ name: Swift.String) -> Swift.Int?? {
                guard let text = values[name] else { return .some(nil) }
                guard let number = Swift.Int(text), number > 0 else { return nil }
                return .some(number)
            }
        }
    }
#endif
