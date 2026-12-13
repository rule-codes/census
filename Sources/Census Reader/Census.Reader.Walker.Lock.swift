#if Reader
    internal import Census
    internal import SwiftSyntax

    extension Census.Reader.Walker {
        struct Lock {
            var type: Swift.String
            var reason: Swift.String
        }
    }

    extension Census.Reader.Walker.Lock {
        init?(_ binding: PatternBindingSyntax, in node: VariableDeclSyntax) {
            let made = binding.initializer?.value.as(FunctionCallExprSyntax.self)
            let permits = made?.arguments.first { $0.label?.text == "capacity" }?.expression.trimmedDescription
            let chain = binding.typeAnnotation.map { Self.chain($0.type) } ?? made.map { Self.chain($0.calledExpression) } ?? []
            guard let type = Census.Lock.type(written: chain, permits: permits) else { return nil }
            self.init(type: type, reason: Self.reason(node))
        }
    }

    extension Census.Reader.Walker.Lock {
        static let pointers: Swift.Set<Swift.String> = ["UnsafeMutablePointer", "UnsafePointer"]

        static func chain(_ type: TypeSyntax) -> [Swift.String] {
            if let optional = type.as(OptionalTypeSyntax.self) { return chain(optional.wrappedType) }
            if let unwrapped = type.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) { return chain(unwrapped.wrappedType) }
            if let pointer = type.as(IdentifierTypeSyntax.self), pointers.contains(pointer.name.text),
                let pointee = pointer.genericArgumentClause?.arguments.first?.argument.as(TypeSyntax.self)
            {
                return chain(pointee)
            }
            return Census.Reader.Walker.Visitor.chain(type).map { module, names in module.isEmpty ? names : [module] + names } ?? []
        }

        static func chain(_ callee: ExprSyntax) -> [Swift.String] {
            if let specialised = callee.as(GenericSpecializationExprSyntax.self) { return chain(specialised.expression) }
            if let named = callee.as(DeclReferenceExprSyntax.self) { return [Census.Reader.Walker.Visitor.strip(named.baseName.text)] }
            guard let member = callee.as(MemberAccessExprSyntax.self), let base = member.base else { return [] }
            let name = Census.Reader.Walker.Visitor.strip(member.declName.baseName.text)
            return name == "init" ? chain(base) : chain(base) + [name]
        }

        static func reason(_ node: VariableDeclSyntax) -> Swift.String {
            var reason = ""
            for piece in node.leadingTrivia {
                guard case .lineComment(let text) = piece else { continue }
                let comment = text.dropFirst(2).drop { $0 == " " }
                guard comment.hasPrefix("REASON:") else { continue }
                reason = Census.Reader.Walker.Signature.spaced(Swift.String(comment.dropFirst("REASON:".count)))
            }
            return reason
        }
    }
#endif
