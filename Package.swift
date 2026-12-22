// swift-tools-version: 6.4

import CompilerPluginSupport
import PackageDescription

let package = Package(
    name: "operation",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "Operation", targets: ["Operation"]),
        .library(name: "Operation Test Support", targets: ["Operation Test Support"]),
        .library(name: "Operation Walk", targets: ["Operation Walk"]),
        .library(name: "Operation Syntax", targets: ["Operation Syntax"]),
        .library(name: "Operation Macro", targets: ["Operation Macro"]),
    ],
    traits: [
        .trait(
            name: "Syntax",
            description: "Operation Syntax and the Operations macro, which take swift-syntax and algebra"
        ),
        .trait(
            name: "Walk",
            description: "Operation Walk, which takes either"
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/compiler", branch: "main"),
        .package(url: "https://github.com/rule-codes/either", branch: "main"),
        .package(url: "https://github.com/rule-codes/algebra", branch: "main", traits: [.defaults, "Syntax"]),
        .package(url: "https://github.com/swiftlang/swift-syntax.git", "604.0.0"..<"605.0.0"),
    ],
    targets: [
        .target(
            name: "Operation",
            dependencies: [],
            path: "Sources/Operation"
        ),
        .target(
            name: "Operation Walk",
            dependencies: [
                .target(name: "Operation"),
                .product(name: "Either", package: "either", condition: .when(traits: ["Walk"])),
            ]
        ),
        .target(
            name: "Operation Test Support",
            dependencies: [
                .target(name: "Operation")
            ],
            path: "Tests/Support"
        ),
        .testTarget(
            name: "Operation Tests",
            dependencies: [
                .target(name: "Operation"),
                .target(name: "Operation Test Support"),
                .target(name: "Operation Walk"),
                .product(name: "Either", package: "either", condition: .when(traits: ["Walk"])),
                .product(name: "Compiler Test Support", package: "compiler"),
            ],
            path: "Tests/Operation Tests",
            resources: [.copy("Fixtures")]
        ),
        .target(
            name: "Operation Syntax",
            dependencies: [
                .target(name: "Operation"),
                .product(name: "Algebra Shape Syntax", package: "algebra", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
            ]
        ),
        .macro(
            name: "Operation Macro Plugin",
            dependencies: [
                .target(name: "Operation Syntax"),
                .product(name: "Algebra Shape Syntax", package: "algebra", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
            ]
        ),
        .target(
            name: "Operation Macro",
            dependencies: [
                .target(name: "Operation Macro Plugin"),
                .target(name: "Operation"),
            ]
        ),
        .testTarget(
            name: "Operation Macro Tests",
            dependencies: [
                .target(name: "Operation"),
                .target(name: "Operation Syntax"),
                .target(name: "Operation Macro"),
                .target(name: "Operation Macro Plugin"),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftSyntaxMacroExpansion", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
