#if Reader
    internal import Census
    internal import SwiftSyntax

    extension Census.Reader {
        /// How a file's content is wrapped in conditional compilation: the same reading as the lint rule
        /// `unnamed product trait` makes, until rule-codes/rule#49 gives both one definition.
        enum Gate: Sendable, Equatable {
            /// The file holds nothing but imports.
            case none
            /// Every statement but an import is an `#if` whose first condition names these identifiers.
            case gated(Swift.Set<Swift.String>)
            /// Some of the file's content is outside any `#if`.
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

        /// The gate of a target whose files have `gates`, of the traits `declared`: the identifiers every gated file
        /// names that are declared traits. None when a file is open or no file is gated.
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

    extension Census.Reader {
        /// The identifiers that the conditions of a file's `#if` clauses name, at any depth.
        final class Conditions: SyntaxVisitor {
            var identifiers: Swift.Set<Swift.String> = []

            init() { super.init(viewMode: .sourceAccurate) }

            override func visit(_ node: IfConfigClauseSyntax) -> SyntaxVisitorContinueKind {
                if let condition = node.condition {
                    for token in condition.tokens(viewMode: .sourceAccurate) {
                        if case .identifier(let name) = token.tokenKind { identifiers.insert(name) }
                    }
                }
                return .visitChildren
            }
        }
    }
#endif
