import SwiftCompilerPlugin
import SwiftSyntaxMacros

#if Syntax
    @main
    struct Plugin: CompilerPlugin {
        let providingMacros: [any SwiftSyntaxMacros.Macro.Type] = [Macro.self]
    }
#else
    @main
    struct Plugin: CompilerPlugin {
        let providingMacros: [any SwiftSyntaxMacros.Macro.Type] = []
    }
#endif
