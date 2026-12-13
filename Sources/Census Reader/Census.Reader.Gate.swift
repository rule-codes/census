#if Reader
    internal import Census
    internal import SwiftSyntax

    extension Census.Reader {
        enum Gate: Sendable, Equatable {
            case none
            case gated(Swift.Set<Swift.String>)
            case open
        }
    }

    extension Census.Reader.Gate {
        init(statements: CodeBlockItemListSyntax) {
            var identifiers: Swift.Set<Swift.String> = []
            var content = false
            for statement in statements {
                if statement.item.as(ImportDeclSyntax.self) != nil { continue }
                content = true
                guard let conditional = statement.item.as(IfConfigDeclSyntax.self),
                    let condition = conditional.clauses.first?.condition
                else {
                    self = .open
                    return
                }
                for token in condition.tokens(viewMode: .sourceAccurate) {
                    if case .identifier(let name) = token.tokenKind { identifiers.insert(name) }
                }
            }
            self = content ? .gated(identifiers) : .none
        }

        static func traits(of gates: [Self], declared: Swift.Set<Swift.String>) -> [Swift.String] {
            var common: Swift.Set<Swift.String>?
            for gate in gates {
                switch gate {
                case .none: continue
                case .open: return []
                case .gated(let identifiers): common = (common ?? identifiers).intersection(identifiers)
                }
            }
            return (common ?? []).intersection(declared).sorted()
        }
    }
#endif
