#if Reader
    internal import Cardinal
    internal import Census
    internal import SwiftSyntax
    internal import Text

    extension Census.Reader.Walker {
        final class Visitor: SyntaxVisitor {
            var facts = Census.Reader.Facts()
            /// How often each member name is used.
            var uses: [Swift.String: Swift.Int] = [:]
            let location: Census.Reader.Walker.Location
            var scopes: [Scope] = []
            /// Whether each visited scope-bearing declaration pushed a scope.
            var pushed: [Swift.Bool] = []
            let converter: SourceLocationConverter

            init(tree: SourceFileSyntax, at location: Census.Reader.Walker.Location) {
                self.location = location
                converter = SourceLocationConverter(fileName: "", tree: tree)
                super.init(viewMode: .sourceAccurate)
            }

            var from: [Swift.String] {
                scopes.last { $0.kind != .generics }?.path ?? []
            }

            var moduleSelector: Swift.String {
                scopes.last { $0.kind != .generics }?.moduleSelector ?? ""
            }

            /// The requirements of the extension that encloses what is declared here, when one does.
            var requirements: Swift.String {
                scopes.last { $0.kind == .extension }?.requirements ?? ""
            }

            func line(_ node: some SyntaxProtocol) -> Text.Line.Number {
                .init(Swift.UInt(node.startLocation(converter: converter).line))
            }

            override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
                declare(
                    node,
                    name: node.name,
                    kind: .`struct`,
                    modifiers: node.modifiers,
                    generics: node.genericParameterClause,
                    inheritance: node.inheritanceClause,
                    members: node.memberBlock
                )
                return .visitChildren
            }
            override func visitPost(_ node: StructDeclSyntax) { pop() }

            override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
                declare(
                    node,
                    name: node.name,
                    kind: .`enum`,
                    modifiers: node.modifiers,
                    generics: node.genericParameterClause,
                    inheritance: node.inheritanceClause,
                    members: node.memberBlock
                )
                return .visitChildren
            }
            override func visitPost(_ node: EnumDeclSyntax) { pop() }

            override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
                declare(
                    node,
                    name: node.name,
                    kind: .`class`,
                    modifiers: node.modifiers,
                    generics: node.genericParameterClause,
                    inheritance: node.inheritanceClause,
                    members: node.memberBlock
                )
                return .visitChildren
            }
            override func visitPost(_ node: ClassDeclSyntax) { pop() }

            override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
                declare(
                    node,
                    name: node.name,
                    kind: .actor,
                    modifiers: node.modifiers,
                    generics: node.genericParameterClause,
                    inheritance: node.inheritanceClause,
                    members: node.memberBlock
                )
                return .visitChildren
            }
            override func visitPost(_ node: ActorDeclSyntax) { pop() }

            override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
                let associated = Self.members(node.memberBlock).compactMap {
                    $0.as(AssociatedTypeDeclSyntax.self).map { Self.strip($0.name.text) }
                }
                declare(
                    node,
                    name: node.name,
                    kind: .`protocol`,
                    modifiers: node.modifiers,
                    generics: nil,
                    inheritance: node.inheritanceClause,
                    members: node.memberBlock,
                    extraGenerics: associated
                )
                return .visitChildren
            }
            override func visitPost(_ node: ProtocolDeclSyntax) { pop() }

            override func visit(_ node: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind {
                if Self.inBody(Syntax(node)) {
                    pushGenerics(node.genericParameterClause)
                    return .visitChildren
                }
                facts.declarations.append(
                    .init(
                        package: location.package,
                        target: location.target,
                        path: .init(from + [Self.strip(node.name.text)]),
                        kind: .typealias,
                        access: effectiveAccess(node.modifiers),
                        generics: Self.names(node.genericParameterClause),
                        aliased: node.initializer.value.trimmedDescription,
                        isInExtension: scopes.last?.kind == .extension,
                        requirements: requirements,
                        module: moduleSelector,
                        condition: Self.condition(Syntax(node)),
                        file: location.file,
                        line: line(node)
                    )
                )
                pushGenerics(node.genericParameterClause)
                return .visitChildren
            }
            override func visitPost(_ node: TypeAliasDeclSyntax) { pop() }

            /// A macro is declared at a path as a type is, and brings its generic parameters into scope for its head.
            override func visit(_ node: MacroDeclSyntax) -> SyntaxVisitorContinueKind {
                if !Self.inBody(Syntax(node)) {
                    facts.declarations.append(
                        .init(
                            package: location.package,
                            target: location.target,
                            path: .init(from + [Self.strip(node.name.text)]),
                            kind: .macro,
                            access: effectiveAccess(node.modifiers),
                            generics: Self.names(node.genericParameterClause),
                            aliased: node.definition?.value.trimmedDescription ?? "",
                            isInExtension: scopes.last?.kind == .extension,
                            requirements: requirements,
                            module: moduleSelector,
                            condition: Self.condition(Syntax(node)),
                            file: location.file,
                            line: line(node)
                        )
                    )
                }
                pushGenerics(node.genericParameterClause)
                return .visitChildren
            }
            override func visitPost(_ node: MacroDeclSyntax) { pop() }

            override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
                let (module, chain) = Self.chain(node.extendedType) ?? ("", [node.extendedType.trimmedDescription])
                let written = Self.access(node.modifiers)
                let members = Self.members(node.memberBlock)
                let publicMembers = members.filter { member in
                    let own = Self.access(Self.modifiers(member))
                    return own == .public || (own == nil && written == .public)
                }.count
                facts.extensions.append(
                    .init(
                        package: location.package,
                        target: location.target,
                        extended: .init(chain),
                        module: module,
                        conformances: Self.inherited(node.inheritanceClause),
                        requirements: node.genericWhereClause?.requirements.trimmedDescription ?? "",
                        surface: Cardinal(Swift.UInt(publicMembers)),
                        nested: Cardinal(Swift.UInt(members.filter(Self.isTypeDeclaration).count)),
                        condition: Self.condition(Syntax(node)),
                        file: location.file,
                        line: line(node)
                    )
                )
                scopes.append(
                    .init(
                        kind: .extension,
                        path: chain,
                        generics: [],
                        moduleSelector: module,
                        access: written == .private ? .fileprivate : written,
                        requirements: Census.Reader.Walker.Signature.spaced(
                            node.genericWhereClause?.requirements.trimmedDescription ?? ""
                        )
                    )
                )
                pushed.append(true)
                return .visitChildren
            }
            override func visitPost(_ node: ExtensionDeclSyntax) { pop() }

            override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
                member(.init(node), at: node.name, modifiers: node.modifiers)
                pushGenerics(node.genericParameterClause)
                return .visitChildren
            }
            override func visitPost(_ node: FunctionDeclSyntax) { pop() }

            override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
                member(.init(node), at: node.initKeyword, modifiers: node.modifiers)
                pushGenerics(node.genericParameterClause)
                return .visitChildren
            }
            override func visitPost(_ node: InitializerDeclSyntax) { pop() }

            override func visit(_ node: SubscriptDeclSyntax) -> SyntaxVisitorContinueKind {
                member(.init(node), at: node.subscriptKeyword, modifiers: node.modifiers)
                pushGenerics(node.genericParameterClause)
                return .visitChildren
            }
            override func visitPost(_ node: SubscriptDeclSyntax) { pop() }

            override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
                for binding in node.bindings {
                    member(.init(binding, in: node), at: binding, modifiers: node.modifiers)
                }
                return .visitChildren
            }

            override func visit(_ node: EnumCaseDeclSyntax) -> SyntaxVisitorContinueKind {
                for element in node.elements {
                    member(.init(element), at: element, modifiers: node.modifiers)
                }
                return .visitChildren
            }

            override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
                if !Self.called(Syntax(node)) { use(Self.spelled(node.declName)) }
                return .visitChildren
            }

            override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
                var callee = node.calledExpression
                if let specialised = callee.as(GenericSpecializationExprSyntax.self) { callee = specialised.expression }
                let named = callee.as(MemberAccessExprSyntax.self)?.declName ?? callee.as(DeclReferenceExprSyntax.self)
                guard let named else { return .visitChildren }
                if named.argumentNames != nil {
                    use(Self.spelled(named))
                } else {
                    let labels = node.arguments.map { $0.label?.text ?? "_" }
                    use(Self.strip(named.baseName.text) + Census.Reader.Walker.Signature.labels(labels))
                }
                return .visitChildren
            }

            override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
                var components = node.path.map { Self.strip($0.name.text) }
                if node.importKindSpecifier != nil, components.count > 1 { components.removeLast() }
                let attributes = node.attributes.compactMap { element -> Swift.String? in
                    element.as(AttributeSyntax.self)?.attributeName.trimmedDescription
                }
                facts.imports.append(
                    .init(
                        package: location.package,
                        target: location.target,
                        module: components.joined(separator: "."),
                        access: Self.access(node.modifiers),
                        isExported: attributes.contains("_exported"),
                        attributes: attributes,
                        condition: Self.condition(Syntax(node))
                    )
                )
                return .skipChildren
            }

            override func visit(_ node: IdentifierTypeSyntax) -> SyntaxVisitorContinueKind {
                if let member = node.parent?.as(MemberTypeSyntax.self), member.baseType.id == node.id {
                    return .visitChildren
                }
                reference(TypeSyntax(node))
                return .visitChildren
            }

            override func visit(_ node: MemberTypeSyntax) -> SyntaxVisitorContinueKind {
                if let member = node.parent?.as(MemberTypeSyntax.self), member.baseType.id == node.id {
                    return .visitChildren
                }
                reference(TypeSyntax(node))
                return .visitChildren
            }

            override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
                if let member = node.parent?.as(MemberAccessExprSyntax.self), member.declName.id == node.id {
                    return .visitChildren
                }
                let name = Self.strip(node.baseName.text)
                guard Self.capitalised(name) else { return .visitChildren }
                var chain = [name]
                var current = Syntax(node)
                while let parent = current.parent {
                    if let specialised = parent.as(GenericSpecializationExprSyntax.self),
                        specialised.expression.id == current.id
                    {
                        current = parent
                        continue
                    }
                    if let member = parent.as(MemberAccessExprSyntax.self), member.base?.id == current.id {
                        let next = Self.strip(member.declName.baseName.text)
                        guard Self.capitalised(next) else { break }
                        chain.append(next)
                        current = parent
                        continue
                    }
                    break
                }
                record(
                    module: node.moduleSelector.map { Self.strip($0.moduleName.text) } ?? "",
                    chain: chain,
                    position: Self.inBody(Syntax(node)) ? .body : .other
                )
                return .visitChildren
            }

            func reference(_ type: TypeSyntax) {
                guard let (module, chain) = Self.chain(type) else { return }
                let position = Self.position(Syntax(type))
                record(module: module, chain: chain, position: position, member: Self.member(heading: Syntax(type), at: position))
            }

            func record(
                module: Swift.String,
                chain: [Swift.String],
                position: Census.Reference.Position,
                member: Swift.String = ""
            ) {
                guard let first = chain.first else { return }
                if first == "Self" && chain.count == 1 { return }
                if first == "_" || first == "Any" && chain.count == 1 { return }
                let generic = module.isEmpty && scopes.contains { $0.generics.contains(first) }
                facts.references.append(
                    .init(
                        package: location.package,
                        target: location.target,
                        from: .init(position == .extension ? [] : from),
                        member: member,
                        written: .init(module: module, chain: .init(chain)),
                        position: position,
                        isGeneric: generic
                    )
                )
            }

            func declare(
                _ node: some DeclSyntaxProtocol,
                name: TokenSyntax,
                kind: Census.Declaration.Kind,
                modifiers: DeclModifierListSyntax,
                generics: GenericParameterClauseSyntax?,
                inheritance: InheritanceClauseSyntax?,
                members: MemberBlockSyntax,
                extraGenerics: [Swift.String] = []
            ) {
                if Self.inBody(Syntax(node)) {
                    pushed.append(false)
                    return
                }
                let path = from + [Self.strip(name.text)]
                let flattened = Self.members(members)
                let cases: Cardinal? =
                    kind == .enum
                    ? Cardinal(Swift.UInt(flattened.reduce(0) { $0 + ($1.as(EnumCaseDeclSyntax.self)?.elements.count ?? 0) }))
                    : nil
                let stored = flattened.reduce(0) { total, member in
                    guard let variable = member.as(VariableDeclSyntax.self) else { return total }
                    return total + Self.storedBindings(variable)
                }
                let enclosing = scopes.last
                let effective = effectiveAccess(modifiers)
                let parameters = Self.names(generics)
                facts.declarations.append(
                    .init(
                        package: location.package,
                        target: location.target,
                        path: .init(path),
                        kind: kind,
                        access: effective,
                        generics: parameters,
                        associated: extraGenerics,
                        cases: cases,
                        stored: Cardinal(Swift.UInt(stored)),
                        inherits: Self.inherited(inheritance),
                        isInExtension: enclosing?.kind == .extension,
                        requirements: requirements,
                        module: moduleSelector,
                        condition: Self.condition(Syntax(node)),
                        file: location.file,
                        line: line(node)
                    )
                )
                scopes.append(
                    .init(
                        kind: .type,
                        path: path,
                        generics: parameters + extraGenerics,
                        moduleSelector: moduleSelector,
                        access: effective
                    )
                )
                pushed.append(true)
            }

            /// Records a member that is not local to a body, at the line of
            /// `node`, its name. An enum case and a protocol's requirement take
            /// the access of their type.
            func member(
                _ signature: Census.Reader.Walker.Signature,
                at node: some SyntaxProtocol,
                modifiers: DeclModifierListSyntax
            ) {
                if Self.local(Syntax(node)) { return }
                let enclosing = scopes.last
                var access = effectiveAccess(modifiers)
                if let enclosing, enclosing.kind == .type, signature.kind == .case || Self.requirement(Syntax(node)) {
                    access = enclosing.access ?? access
                }
                let written = modifiers.map(\.name.text)
                facts.members.append(
                    .init(
                        package: location.package,
                        target: location.target,
                        owner: .init(from),
                        isInExtension: enclosing?.kind == .extension,
                        kind: signature.kind,
                        name: signature.name,
                        access: access,
                        isStatic: written.contains("static") || written.contains("class"),
                        isMutating: signature.mutating || written.contains("mutating"),
                        isAsync: signature.async,
                        thrown: signature.thrown,
                        generics: signature.generics,
                        parameters: signature.parameters,
                        names: signature.names,
                        defaults: signature.defaults,
                        result: signature.result,
                        isStored: signature.stored,
                        condition: Self.condition(Syntax(node)),
                        file: location.file,
                        line: line(node)
                    )
                )
            }

            func use(_ name: Swift.String) {
                guard !name.isEmpty, !Self.capitalised(name) else { return }
                uses[name, default: 0] += 1
            }

            func pushGenerics(_ clause: GenericParameterClauseSyntax?) {
                let names = Self.names(clause)
                guard !names.isEmpty else {
                    pushed.append(false)
                    return
                }
                scopes.append(.init(kind: .generics, path: [], generics: names, moduleSelector: "", access: nil))
                pushed.append(true)
            }

            func pop() {
                if pushed.popLast() == true { scopes.removeLast() }
            }

            /// The written access level; else the one written on the
            /// enclosing extension (`private` there is `fileprivate`); else
            /// `internal`.
            func effectiveAccess(_ modifiers: DeclModifierListSyntax) -> Census.Access {
                if let written = Self.access(modifiers) { return written }
                if let enclosing = scopes.last, enclosing.kind == .extension, let inherited = enclosing.access {
                    return inherited
                }
                return .internal
            }
        }
    }

    extension Census.Reader.Walker.Visitor {
        static func strip(_ text: Swift.String) -> Swift.String {
            guard text.hasPrefix("`"), text.hasSuffix("`"), text.count >= 2 else { return text }
            return Swift.String(text.dropFirst().dropLast())
        }

        static func capitalised(_ name: Swift.String) -> Swift.Bool {
            // swift-linter:disable:next string utf8 scanning
            // REASON: an identifier may start with any Unicode letter; only its scalar properties say it is uppercase.
            guard let first = name.unicodeScalars.first else { return false }
            return first.properties.isUppercase
        }

        /// The chain a type names: `(module, ["A", "B"])` for `Module::A<X>.B`.
        static func chain(_ type: TypeSyntax) -> (Swift.String, [Swift.String])? {
            if let identifier = type.as(IdentifierTypeSyntax.self) {
                return (identifier.moduleSelector.map { strip($0.moduleName.text) } ?? "", [strip(identifier.name.text)])
            }
            if let member = type.as(MemberTypeSyntax.self) {
                guard let (module, base) = chain(member.baseType) else { return nil }
                return (module, base + [strip(member.name.text)])
            }
            if let attributed = type.as(AttributedTypeSyntax.self) {
                return chain(attributed.baseType)
            }
            return nil
        }

        /// The written access level, or none. `open` is public; a setter's
        /// own level (`private(set)`) is not the declaration's.
        static func access(_ modifiers: DeclModifierListSyntax) -> Census.Access? {
            for modifier in modifiers where modifier.detail == nil {
                if modifier.name.text == "open" { return .public }
                if let written = Census.Access(rawValue: modifier.name.text) { return written }
            }
            return nil
        }

        static func modifiers(_ declaration: DeclSyntax) -> DeclModifierListSyntax {
            declaration.asProtocol((any WithModifiersSyntax).self)?.modifiers ?? []
        }

        static func names(_ clause: GenericParameterClauseSyntax?) -> [Swift.String] {
            clause?.parameters.map { strip($0.name.text) } ?? []
        }

        static func inherited(_ clause: InheritanceClauseSyntax?) -> [Swift.String] {
            clause?.inheritedTypes.map { $0.type.trimmedDescription } ?? []
        }

        static func isTypeDeclaration(_ declaration: DeclSyntax) -> Swift.Bool {
            declaration.is(StructDeclSyntax.self) || declaration.is(EnumDeclSyntax.self)
                || declaration.is(ClassDeclSyntax.self) || declaration.is(ActorDeclSyntax.self)
                || declaration.is(ProtocolDeclSyntax.self) || declaration.is(TypeAliasDeclSyntax.self)
        }

        /// The member declarations of a body, with every `#if` clause opened.
        static func members(_ block: MemberBlockSyntax) -> [DeclSyntax] {
            var result: [DeclSyntax] = []
            func collect(_ list: MemberBlockItemListSyntax) {
                for item in list {
                    if let conditional = item.decl.as(IfConfigDeclSyntax.self) {
                        for clause in conditional.clauses {
                            if case .decls(let nested) = clause.elements { collect(nested) }
                        }
                    } else {
                        result.append(item.decl)
                    }
                }
            }
            collect(block.members)
            return result
        }

        /// The stored instance properties one `var` or `let` declares: each
        /// binding without accessors, or with only observers.
        static func storedBindings(_ variable: VariableDeclSyntax) -> Swift.Int {
            if variable.modifiers.contains(where: { ["static", "class"].contains($0.name.text) }) { return 0 }
            return variable.bindings.filter { binding in
                guard let block = binding.accessorBlock else { return true }
                switch block.accessors {
                case .getter: return false

                case .accessors(let accessors):
                    return accessors.allSatisfy { ["willSet", "didSet"].contains($0.accessorSpecifier.text) }
                }
            }.count
        }

        /// Whether `node` sits inside a function, accessor or closure body.
        static func inBody(_ node: Syntax) -> Swift.Bool {
            var current = node
            while let parent = current.parent {
                if parent.is(CodeBlockSyntax.self) || parent.is(ClosureExprSyntax.self) { return true }
                if let block = parent.as(AccessorBlockSyntax.self), case .getter = block.accessors { return true }
                if parent.is(MemberBlockSyntax.self) || parent.is(SourceFileSyntax.self) { return false }
                current = parent
            }
            return false
        }

        /// Whether `node` is local: anywhere inside a function, accessor or
        /// closure body, a local type's members included.
        static func local(_ node: Syntax) -> Swift.Bool {
            var current = node
            while let parent = current.parent {
                if parent.is(CodeBlockSyntax.self) || parent.is(ClosureExprSyntax.self) { return true }
                if let block = parent.as(AccessorBlockSyntax.self), case .getter = block.accessors { return true }
                current = parent
            }
            return false
        }

        /// Whether `node` is declared directly in a protocol's body.
        static func requirement(_ node: Syntax) -> Swift.Bool {
            var current = node
            while let parent = current.parent {
                if parent.is(MemberBlockSyntax.self) { return parent.parent?.is(ProtocolDeclSyntax.self) == true }
                current = parent
            }
            return false
        }

        /// Whether `node` is what a call calls, generic arguments aside.
        static func called(_ node: Syntax) -> Swift.Bool {
            var current = node
            if let parent = current.parent?.as(GenericSpecializationExprSyntax.self), parent.expression.id == current.id {
                current = Syntax(parent)
            }
            return current.parent?.as(FunctionCallExprSyntax.self)?.calledExpression.id == current.id
        }

        /// A name as a reference writes it: `name`, or `name(a:_:)` when it
        /// carries argument labels.
        static func spelled(_ reference: DeclReferenceExprSyntax) -> Swift.String {
            let name = strip(reference.baseName.text)
            guard let labels = reference.argumentNames else { return name }
            return name + Census.Reader.Walker.Signature.labels(labels.arguments.map(\.name.text))
        }

        /// The member whose head names the type at `node`, spelled as a reference; empty when `position` is no place in
        /// a member's head, or the member is local to a body.
        static func member(heading node: Syntax, at position: Census.Reference.Position) -> Swift.String {
            switch position {
            case .parameter, .return, .stored, .case, .genericArgument, .constraint, .other: break
            case .body, .inheritance, .extension, .alias: return ""
            }
            var current = node
            while let parent = current.parent {
                if let function = parent.as(FunctionDeclSyntax.self) {
                    return Census.Reader.Walker.Signature(function).name
                }
                if let initializer = parent.as(InitializerDeclSyntax.self) {
                    return Census.Reader.Walker.Signature(initializer).name
                }
                if let declared = parent.as(SubscriptDeclSyntax.self) {
                    return Census.Reader.Walker.Signature(declared).name
                }
                if let binding = parent.as(PatternBindingSyntax.self),
                    let variable = binding.parent?.parent?.as(VariableDeclSyntax.self)
                {
                    return Census.Reader.Walker.Signature(binding, in: variable).name
                }
                if let element = parent.as(EnumCaseElementSyntax.self) {
                    return Census.Reader.Walker.Signature(element).name
                }
                if parent.is(MemberBlockSyntax.self) || parent.is(SourceFileSyntax.self) { return "" }
                current = parent
            }
            return ""
        }

        /// Where, outside a body, a type is named.
        static func position(_ node: Syntax) -> Census.Reference.Position {
            if inBody(node) { return .body }
            var current = node
            while let parent = current.parent {
                if parent.is(GenericArgumentSyntax.self) { return .genericArgument }
                if parent.is(InheritanceClauseSyntax.self) { return .inheritance }
                if parent.is(GenericWhereClauseSyntax.self) || parent.is(GenericParameterSyntax.self) {
                    return .constraint
                }
                if let declaration = parent.as(ExtensionDeclSyntax.self), declaration.extendedType.id == current.id {
                    return .extension
                }
                if parent.is(TypeInitializerClauseSyntax.self) {
                    return parent.parent?.is(TypeAliasDeclSyntax.self) == true ? .alias : .other
                }
                if parent.is(EnumCaseParameterSyntax.self) { return .case }
                if parent.is(FunctionParameterSyntax.self) || parent.is(ClosureParameterSyntax.self) {
                    return .parameter
                }
                if parent.is(ReturnClauseSyntax.self), parent.parent?.is(FunctionTypeSyntax.self) != true {
                    return .return
                }
                if parent.is(TypeAnnotationSyntax.self), let binding = parent.parent?.as(PatternBindingSyntax.self) {
                    guard let block = binding.accessorBlock else { return .stored }
                    switch block.accessors {
                    case .getter: return .return

                    case .accessors(let accessors):
                        let observers = accessors.allSatisfy { ["willSet", "didSet"].contains($0.accessorSpecifier.text) }
                        return observers ? .stored : .return
                    }
                }
                if parent.isProtocol((any DeclSyntaxProtocol).self) || parent.is(MemberBlockSyntax.self) {
                    return .other
                }
                current = parent
            }
            return .other
        }

        /// The text of the enclosing `#if` clause chain, outermost first:
        /// `A`, `!(A) && B` for an `#elseif B`, `!(A) && !(B)` for an `#else`.
        static func condition(_ node: Syntax) -> Swift.String {
            var parts: [Swift.String] = []
            var current = node
            while let parent = current.parent {
                if let clause = parent.as(IfConfigClauseSyntax.self),
                    let declaration = clause.parent?.parent?.as(IfConfigDeclSyntax.self)
                {
                    var terms: [Swift.String] = []
                    for other in declaration.clauses {
                        if other.id == clause.id {
                            if let condition = other.condition { terms.append(condition.trimmedDescription) }
                            break
                        }
                        if let condition = other.condition { terms.append("!(\(condition.trimmedDescription))") }
                    }
                    let text = terms.joined(separator: " && ")
                    parts.append(text)
                }
                current = parent
            }
            let ordered = parts.reversed()
            if ordered.count <= 1 { return ordered.first ?? "" }
            return ordered.map { $0.contains("&&") || $0.contains("||") ? "(\($0))" : $0 }.joined(separator: " && ")
        }
    }
#endif
