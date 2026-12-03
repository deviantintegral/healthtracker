// swift-tools-version: 6.0
import PackageDescription

// Apple-only: SwiftData is not available on Linux. Never import SwiftUI,
// UIKit or AppKit here; UI code belongs in the app target.
let package = Package(
    name: "HealthStore",
    platforms: [.iOS("27.0"), .macOS("27.0")],
    products: [
        .library(name: "HealthStore", targets: ["HealthStore"]),
    ],
    dependencies: [
        .package(path: "../HealthCore"),
    ],
    targets: [
        .target(name: "HealthStore", dependencies: ["HealthCore"]),
        .testTarget(name: "HealthStoreTests", dependencies: ["HealthStore"]),
    ]
)
