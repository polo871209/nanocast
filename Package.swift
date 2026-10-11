// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "NanocastWorkspace",
    platforms: [.macOS(.v27)],
    products: [
        .library(name: "FileIndexing", targets: ["FileIndexing"]),
        .library(name: "ProcessIO", targets: ["ProcessIO"])
    ],
    dependencies: [
        .package(path: "Packages/CalculatorEngine")
    ],
    targets: [
        .target(name: "FileIndexing"),
        .target(name: "ProcessIO"),
        .target(
            name: "Nanocast",
            dependencies: ["CalculatorEngine", "FileIndexing", "ProcessIO"],
            path: "Nanocast",
            exclude: ["Assets.xcassets", "nanocast.icon", "Info.plist", "Nanocast.entitlements"]),
        .executableTarget(name: "ClipboardTextHelper", path: "Helpers/ClipboardTextHelper"),
        .executableTarget(
            name: "FileIndexHelper", dependencies: ["FileIndexing"], path: "Helpers/FileIndexHelper"),
        .testTarget(
            name: "NanocastTests",
            dependencies: ["Nanocast", "CalculatorEngine", "FileIndexing", "ProcessIO", "ClipboardTextHelper"],
            resources: [.copy("Fixtures")]),
        .testTarget(
            name: "NanocastEndToEndTests", exclude: ["NanocastEndToEndTests.entitlements"]),
        .testTarget(
            name: "CalculatorEngineTests", dependencies: ["CalculatorEngine"],
            path: "Packages/CalculatorEngine/Tests/CalculatorEngineTests")
    ]
)
