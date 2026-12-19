#if Reader
    internal import Census
    internal import SwiftSyntax

    extension Census.Reader.Walker {
        enum Logic {}
    }

    extension Census.Reader.Walker.Logic {
        static func holds(_ items: CodeBlockItemListSyntax?, property: Swift.Bool) -> Swift.Bool {
            guard let items, !items.isEmpty else { return false }
            if isSugar(items, property: property) { return false }
            return !items.allSatisfy(isAssignment)
        }

        static func getter(_ block: AccessorBlockSyntax?) -> CodeBlockItemListSyntax? {
            guard let block else { return nil }
            switch block.accessors {
            case .getter(let items):
                return items

            case .accessors(let accessors):
                return accessors.first { $0.accessorSpecifier.tokenKind == .keyword(.get) }?.body?.statements
            }
        }

        static func isAssignment(_ item: CodeBlockItemSyntax) -> Swift.Bool {
            guard let sequence = item.item.as(SequenceExprSyntax.self) else { return false }
            let elements = Swift.Array(sequence.elements)
            guard elements.count == 3, elements[1].is(AssignmentExprSyntax.self) else { return false }
            let target = elements[0]
            let named = target.is(DeclReferenceExprSyntax.self) || target.as(MemberAccessExprSyntax.self)?.base?.trimmedDescription == "self"
            let value = elements[2]
            let plain =
                value.is(DeclReferenceExprSyntax.self) || value.is(IntegerLiteralExprSyntax.self)
                || value.is(BooleanLiteralExprSyntax.self) || value.is(StringLiteralExprSyntax.self)
                || value.is(NilLiteralExprSyntax.self) || value.is(FloatLiteralExprSyntax.self)
            return named && plain
        }

        static func isSugar(_ items: CodeBlockItemListSyntax, property: Swift.Bool) -> Swift.Bool {
            guard items.count == 1, let item = items.first else { return false }
            let expression: ExprSyntax? =
                if let statement = item.item.as(ReturnStmtSyntax.self) {
                    statement.expression
                } else {
                    item.item.as(ExprSyntax.self)
                }
            guard var expression else { return false }
            if let subscripted = expression.as(SubscriptCallExprSyntax.self) {
                return subscripted.calledExpression.trimmedDescription == "self"
            }
            while true {
                if let wrapped = expression.as(TryExprSyntax.self) {
                    expression = wrapped.expression
                } else if let wrapped = expression.as(AwaitExprSyntax.self) {
                    expression = wrapped.expression
                } else {
                    break
                }
            }
            guard let call = expression.as(FunctionCallExprSyntax.self),
                property ? isInitializer(call.calledExpression) : isStaticOrInitializer(call.calledExpression)
            else {
                return false
            }
            return call.arguments.contains { argument in
                let text = argument.expression.trimmedDescription
                return text == "self" || text == "&self"
            }
        }

        static func isStaticOrInitializer(_ callee: ExprSyntax) -> Swift.Bool {
            if let member = callee.as(MemberAccessExprSyntax.self) {
                guard let base = member.base else { return member.declName.baseName.text == "init" }
                return isType(base.trimmedDescription)
            }
            if let reference = callee.as(DeclReferenceExprSyntax.self) {
                return isType(reference.baseName.text)
            }
            if let specialized = callee.as(GenericSpecializationExprSyntax.self) {
                return isStaticOrInitializer(specialized.expression)
            }
            return false
        }

        static func isInitializer(_ callee: ExprSyntax) -> Swift.Bool {
            if let member = callee.as(MemberAccessExprSyntax.self) {
                let name = member.declName.baseName.text
                return name == "init" || isType(name)
            }
            if let reference = callee.as(DeclReferenceExprSyntax.self) {
                return isType(reference.baseName.text)
            }
            if let specialized = callee.as(GenericSpecializationExprSyntax.self) {
                return isInitializer(specialized.expression)
            }
            return false
        }

        static func isType(_ text: Swift.String) -> Swift.Bool {
            guard let leaf = text.split(separator: ".").last, let first = leaf.first else { return false }
            return first.isUppercase || leaf == "Self"
        }
    }
#endif
