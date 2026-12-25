#if Syntax
    import SwiftParser
    public import SwiftSyntax
    import SwiftSyntaxBuilder
    public import Algebra_Shape_Syntax

    extension Operation.Derivation {
        // UNFROZEN: the options the macro reads from its attribute grow with the macro.
        public struct Input {
            public let attributes: [AttributeSyntax]
            public let conformances: [String]

            public var access: String?

            public init(attributes: [AttributeSyntax] = [], conformances: [String] = [], access: String? = nil) {
                self.attributes = attributes
                self.conformances = conformances
                self.access = access
            }

            public init(_ node: AttributeSyntax) throws(Algebra.Shape.Failure) {
                var conformances: [String] = []
                if let argument = node.arguments?.as(LabeledExprListSyntax.self)?.first(where: { $0.label?.text == "inputConformances" }) {
                    guard let array = argument.expression.as(ArrayExprSyntax.self) else {
                        throw Algebra.Shape.Failure("inputConformances requires an array of literal protocol names")
                    }
                    for element in array.elements {
                        guard let text = element.expression.as(StringLiteralExprSyntax.self)?.representedLiteralValue else {
                            throw Algebra.Shape.Failure("inputConformances requires literal protocol names")
                        }
                        let parsed = TypeSyntax(stringLiteral: text)
                        guard !parsed.hasError, parsed.is(IdentifierTypeSyntax.self) || parsed.is(MemberTypeSyntax.self) else {
                            throw Algebra.Shape.Failure("inputConformances requires protocol type names")
                        }
                        conformances.append(parsed.trimmedDescription)
                    }
                }
                var attributes: [AttributeSyntax] = []
                var readingAttributes = false
                for argument in node.arguments?.as(LabeledExprListSyntax.self) ?? [] {
                    if argument.label?.text == "inputAttributes" { readingAttributes = true }
                    guard readingAttributes else { continue }
                    guard let text = argument.expression.as(StringLiteralExprSyntax.self)?.representedLiteralValue else {
                        throw Algebra.Shape.Failure("inputAttributes requires literal attribute strings without interpolation")
                    }
                    let parsed = DeclSyntax(stringLiteral: text + "\nstruct _Input {}")
                    guard !parsed.hasError, let structure = parsed.as(StructDeclSyntax.self),
                        structure.name.text == "_Input", structure.memberBlock.members.isEmpty,
                        structure.modifiers.isEmpty, !structure.attributes.isEmpty,
                        structure.attributes.allSatisfy({ $0.is(AttributeSyntax.self) })
                    else {
                        throw Algebra.Shape.Failure("inputAttributes accepts only attributes, for example \"@Finite\"")
                    }
                    attributes += structure.attributes.compactMap { $0.as(AttributeSyntax.self) }
                }
                self.attributes = attributes
                self.conformances = conformances
                access = nil
            }
        }
    }

    extension Operation.Derivation.Input: Swift.Sendable {}

    @available(*, unavailable, message: "it holds syntax nodes, which compare by identity, so equal source would compare unequal")
    extension Operation.Derivation.Input: Swift.Hashable {}
#endif
