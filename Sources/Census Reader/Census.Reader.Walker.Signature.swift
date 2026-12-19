#if Reader
    internal import Census
    internal import SwiftSyntax

    extension Census.Reader.Walker {
        struct Signature {
            var kind: Census.Member.Kind
            var name: Swift.String
            var generics: [Swift.String] = []
            var parameters: [Swift.String] = []
            var names: [Swift.String] = []
            var defaults: [Swift.String] = []
            var async = false
            var thrown = ""
            var result = ""
            var stored = false
            var mutating = false
            var logic = false
        }
    }

    extension Census.Reader.Walker.Signature {
        init(_ node: FunctionDeclSyntax) {
            let list = node.signature.parameterClause.parameters
            let labels =
                if case .identifier = node.name.tokenKind {
                    list.map(\.firstName.text)
                } else {
                    list.map { _ in "_" }
                }
            self.init(kind: .func, name: Self.strip(node.name.text) + Self.labels(labels))
            generics = Census.Reader.Walker.Visitor.names(node.genericParameterClause)
            parameters = Self.types(list)
            names = Self.names(list)
            defaults = Self.defaults(list)
            effects(node.signature.effectSpecifiers)
            result = node.signature.returnClause.map { Self.written($0.type) } ?? ""
            logic = Census.Reader.Walker.Logic.holds(node.body?.statements, property: false)
        }

        init(_ node: InitializerDeclSyntax) {
            let list = node.signature.parameterClause.parameters
            self.init(kind: .`init`, name: "init" + Self.labels(list.map(\.firstName.text)))
            generics = Census.Reader.Walker.Visitor.names(node.genericParameterClause)
            parameters = Self.types(list)
            names = Self.names(list)
            defaults = Self.defaults(list)
            effects(node.signature.effectSpecifiers)
            logic = Census.Reader.Walker.Logic.holds(node.body?.statements, property: false)
        }

        init(_ node: SubscriptDeclSyntax) {
            let list = node.parameterClause.parameters
            let labels = list.map { $0.secondName == nil ? "_" : $0.firstName.text }
            self.init(kind: .subscript, name: "subscript" + Self.labels(labels))
            generics = Census.Reader.Walker.Visitor.names(node.genericParameterClause)
            parameters = Self.types(list)
            names = Self.names(list)
            defaults = Self.defaults(list)
            result = Self.written(node.returnClause.type)
            accessors(node.accessorBlock)
            stored = false
            logic = Census.Reader.Walker.Logic.holds(Census.Reader.Walker.Logic.getter(node.accessorBlock), property: true)
        }

        init(_ binding: PatternBindingSyntax, in node: VariableDeclSyntax) {
            let name =
                binding.pattern.as(IdentifierPatternSyntax.self).map { Self.strip($0.identifier.text) }
                ?? binding.pattern.trimmedDescription
            self.init(kind: node.bindingSpecifier.tokenKind == .keyword(.let) ? .let : .var, name: name)
            accessors(binding.accessorBlock)
            logic =
                if let closure = binding.initializer?.value.as(ClosureExprSyntax.self) {
                    Census.Reader.Walker.Logic.holds(closure.statements, property: false)
                } else {
                    Census.Reader.Walker.Logic.holds(Census.Reader.Walker.Logic.getter(binding.accessorBlock), property: true)
                }
            if let written = binding.typeAnnotation {
                result = Self.written(written.type)
            } else if binding.initializer == nil {
                var passed = false
                for other in node.bindings {
                    if other.id == binding.id {
                        passed = true
                    } else if passed, let written = other.typeAnnotation {
                        result = Self.written(written.type)
                        break
                    } else if passed, other.initializer != nil {
                        break
                    }
                }
            }
        }

        init(_ element: EnumCaseElementSyntax) {
            self.init(kind: .case, name: Self.strip(element.name.text))
            let list = element.parameterClause?.parameters
            parameters = list?.map { Self.written($0.type) } ?? []
            names = list?.map { ($0.secondName ?? $0.firstName).map { Self.strip($0.text) } ?? "_" } ?? []
            defaults = list?.map { $0.defaultValue.map { Self.spaced($0.value.trimmedDescription) } ?? "" } ?? []
        }
    }

    extension Census.Reader.Walker.Signature {
        static func strip(_ text: Swift.String) -> Swift.String {
            Census.Reader.Walker.Visitor.strip(text)
        }

        static func labels(_ labels: [Swift.String]) -> Swift.String {
            "(" + labels.map { strip($0) + ":" }.joined() + ")"
        }

        static func written(_ type: TypeSyntax) -> Swift.String {
            spaced(type.trimmedDescription)
        }

        static func spaced(_ text: Swift.String) -> Swift.String {
            text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        }

        static func names(_ list: FunctionParameterListSyntax) -> [Swift.String] {
            list.map { strip(($0.secondName ?? $0.firstName).text) }
        }

        static func defaults(_ list: FunctionParameterListSyntax) -> [Swift.String] {
            list.map { $0.defaultValue.map { spaced($0.value.trimmedDescription) } ?? "" }
        }

        static func types(_ list: FunctionParameterListSyntax) -> [Swift.String] {
            list.map { written($0.type) + ($0.ellipsis == nil ? "" : "...") }
        }

        mutating func effects(_ specifiers: (some EffectSpecifiersSyntax)?) {
            Self.effects(&self, specifiers)
        }

        mutating func accessors(_ block: AccessorBlockSyntax?) {
            Self.accessors(&self, block)
        }

        static func effects(_ signature: inout Self, _ specifiers: (some EffectSpecifiersSyntax)?) {
            guard let specifiers else { return }
            signature.async = specifiers.asyncSpecifier != nil
            if let clause = specifiers.throwsClause {
                signature.thrown = clause.type.map(Self.written) ?? clause.throwsSpecifier.text
            }
        }

        static func accessors(_ signature: inout Self, _ block: AccessorBlockSyntax?) {
            guard let block else {
                signature.stored = true
                return
            }
            guard case .accessors(let list) = block.accessors else { return }
            signature.stored = list.allSatisfy { ["willSet", "didSet"].contains($0.accessorSpecifier.text) }
            for accessor in list where accessor.accessorSpecifier.text == "get" {
                signature.effects(accessor.effectSpecifiers)
                if accessor.modifiers.contains(where: { $0.name.text == "mutating" }) { signature.mutating = true }
            }
        }
    }
#endif
