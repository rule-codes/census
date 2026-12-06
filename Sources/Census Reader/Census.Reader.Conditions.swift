#if Reader
    internal import Census
    internal import SwiftSyntax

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
