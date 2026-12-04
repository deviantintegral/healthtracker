// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HealthCore",
    platforms: [.iOS("27.0"), .macOS("27.0")],
    products: [
        .library(name: "HealthCore", targets: ["HealthCore"]),
    ],
    targets: [
        .target(name: "HealthCore", resources: [.copy("Resources/ReferenceFoods.json")]),
        .testTarget(name: "HealthCoreTests", dependencies: ["HealthCore"], resources: [.copy("Fixtures")]),
    ]
)
