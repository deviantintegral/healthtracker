// swift-tools-version: 6.0
import PackageDescription

// Apple-only: App Intents and Core Spotlight are not available on Linux. UI
// frameworks (SwiftUI, UIKit, AppKit), HealthKit and networking stay out of
// this package. Its rules (matching, log targets, answers) live in
// HealthCore, and every write goes through HealthStore's helpers.
let package = Package(
    name: "HealthIntents",
    platforms: [.iOS("27.0"), .macOS("27.0")],
    products: [
        .library(name: "HealthIntents", targets: ["HealthIntents"]),
    ],
    dependencies: [
        .package(path: "../HealthCore"),
        .package(path: "../HealthStore"),
    ],
    targets: [
        .target(name: "HealthIntents", dependencies: ["HealthCore", "HealthStore"]),
        .testTarget(name: "HealthIntentsTests", dependencies: ["HealthIntents"]),
    ]
)
