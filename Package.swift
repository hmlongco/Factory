// swift-tools-version: 6.1
// The swift-tools-version declares the minimum version of Swift required to build this package.

import CompilerPluginSupport
import PackageDescription

let package = Package(
    name: "Factory",
    platforms: [
        .iOS("15.2"),
        .tvOS("15.2"),
        .watchOS(.v9),
        .visionOS(.v1),
        .macOS("12.1"),
        .macCatalyst("15.2")
    ],
    products: [
        // Products define the executables and libraries a package produces, and make them visible to other packages.
        .library(
            name: "FactoryKit",
            targets: ["FactoryKit"]
        ),
        .library(
            name: "FactoryKitDynamic",
            type: .dynamic,
            targets: ["FactoryKit"]
        ),
        .library(
            name: "FactoryTesting",
            targets: ["FactoryTesting"]
        ),
    ],
    dependencies: [
        // Dependencies declare other packages that this package depends on.
        .package(url: "https://github.com/apple/swift-docc-plugin", from: "1.5.0"),
    ],
    targets: [
        // Targets are the basic building blocks of a package. A target can define a module or a test suite.
        // Targets can depend on other targets in this package, and on products in packages this package depends on.
        .target(
            name: "FactoryKit",
            dependencies: [],
            resources: FactoryResources.kit,
            swiftSettings: FactorySwiftSetting.common
        ),
        .target(
            name: "FactoryTesting",
            dependencies: [
                "FactoryKit"
            ],
            swiftSettings: FactorySwiftSetting.common
        ),
        .testTarget(
            name: "FactoryTests",
            dependencies: [
                "FactoryTesting"
            ],
            swiftSettings: FactorySwiftSetting.common
        )
    ],
    swiftLanguageModes: [
        .version("6")
    ]
)

enum FactorySwiftSetting {
    static let common: [SwiftSetting] = [
        .enableExperimentalFeature("StrictConcurrency")
    ]
}

enum FactoryResources {
    // The privacy manifest matters only on Apple platforms. Elsewhere a resource makes SwiftPM generate
    // a `Bundle.module` accessor, which links the full Foundation.
    #if canImport(Darwin)
    static let kit: [Resource] = [.copy("PrivacyInfo.xcprivacy")]
    #else
    static let kit: [Resource] = []
    #endif
}
