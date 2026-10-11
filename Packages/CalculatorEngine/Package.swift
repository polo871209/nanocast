// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "CalculatorEngine",
    platforms: [.macOS(.v27)],
    products: [
        .library(name: "CalculatorEngine", targets: ["CalculatorEngine"])
    ],
    targets: [
        .target(name: "CalculatorEngine"),
        .testTarget(name: "CalculatorEngineTests", dependencies: ["CalculatorEngine"])
    ]
)
