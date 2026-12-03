// swift-tools-version: 6.0
import PackageDescription

// Apple-only: HealthKit and SwiftData are not available on Linux. UI
// frameworks (SwiftUI, UIKit, AppKit) stay out of this package; UI code
// belongs in the app. Only HealthKitGateway.swift imports HealthKit.
let package = Package(
    name: "HealthSync",
    platforms: [.iOS("27.0"), .macOS("27.0")],
    products: [
        .library(name: "HealthSync", targets: ["HealthSync"]),
    ],
    dependencies: [
        .package(path: "../HealthCore"),
        .package(path: "../HealthStore"),
    ],
    targets: [
        .target(name: "HealthSync", dependencies: ["HealthCore", "HealthStore"]),
        .testTarget(name: "HealthSyncTests", dependencies: ["HealthSync", "HealthCore", "HealthStore"]),
    ]
)
