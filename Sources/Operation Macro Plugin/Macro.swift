#if Syntax
    import Operation_Syntax
    import SwiftSyntax
    import SwiftSyntaxBuilder
    import SwiftSyntaxMacros
    import Algebra_Shape_Syntax

    struct Macro: PeerMacro {}

    extension Macro {
        static func expansion(
            of node: AttributeSyntax,
            providingPeersOf declaration: some DeclSyntaxProtocol,
            in context: some MacroExpansionContext
        ) throws(MacroExpansionErrorMessage) -> [DeclSyntax] {
            guard let declaration = declaration.as(ProtocolDeclSyntax.self) else {
                throw MacroExpansionErrorMessage("@Operations applies to a protocol declaration only.")
            }
            let owner = context.lexicalContext.first.flatMap { syntax -> TypeSyntax? in
                if let declaration = syntax.as(EnumDeclSyntax.self) {
                    return TypeSyntax(IdentifierTypeSyntax(name: declaration.name.trimmed))
                }
                if let declaration = syntax.as(StructDeclSyntax.self) {
                    return TypeSyntax(IdentifierTypeSyntax(name: declaration.name.trimmed))
                }
                if let declaration = syntax.as(ExtensionDeclSyntax.self) {
                    return declaration.extendedType.trimmed
                }
                return nil
            }
            guard let owner else {
                throw MacroExpansionErrorMessage("@Operations applies to a protocol nested in the type that will hold its symbols.")
            }
            let analysis = Operation.Analysis(declaration: declaration, owner: owner)
            let diagnostics = analysis.diagnostics + Operation.Derivation.diagnostics(of: analysis)
            guard diagnostics.isEmpty else {
                throw MacroExpansionErrorMessage(
                    "@Operations cannot read every operation: \(diagnostics.joined(separator: "; "))."
                )
            }
            var input: Operation.Derivation.Input
            do throws(Algebra.Shape.Failure) {
                input = try Operation.Derivation.Input(node)
            } catch {
                throw MacroExpansionErrorMessage(error.description)
            }
            let stated = declaration.modifiers.contains {
                [.keyword(.public), .keyword(.package), .keyword(.internal), .keyword(.fileprivate), .keyword(.private)]
                    .contains($0.name.tokenKind)
            }
            if !stated, let enclosing = context.lexicalContext.first?.as(ExtensionDeclSyntax.self) {
                let access = Operation.Derivation.access(among: enclosing.modifiers)
                input.access = access.isEmpty ? nil : String(access.dropLast())
            }
            return Operation.Derivation.peers(of: analysis, input: input)
        }
    }
#endif
