// swift-tools-version: 6.0
import PackageDescription

// Apple-only: Vision and Foundation Models are not available on Linux. UI
// frameworks (SwiftUI, UIKit, AppKit) and networking stay out of this
// package; label rules live in HealthCore.
let package = Package(
    name: "LabelScanning",
    platforms: [.iOS("27.0"), .macOS("27.0")],
    products: [
        .library(name: "LabelScanning", targets: ["LabelScanning"]),
    ],
    dependencies: [
        .package(path: "../HealthCore"),
    ],
    targets: [
        .target(name: "LabelScanning", dependencies: ["HealthCore"]),
        .testTarget(name: "LabelScanningTests", dependencies: [
            "LabelScanning",
            .product(name: "LabelScanEvaluation", package: "HealthCore"),
        ]),
    ]
)
