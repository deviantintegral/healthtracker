// swift-tools-version: 6.0
import PackageDescription

// Apple-only: SwiftData is not available on Linux. UI frameworks (SwiftUI,
// UIKit, AppKit) stay out of this package; UI code belongs in the app.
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
        .target(name: "HealthStore", dependencies: [
            "HealthCore",
            // BarcodeFoodStore defaults to the bundled barcode files.
            .product(name: "HealthCoreReferenceData", package: "HealthCore"),
        ]),
        // Renders CloudKitSchema.ckdb from the synced models. Kept out of the
        // HealthStore target and product, so the app doesn't link it.
        .target(name: "CloudKitSchemaRendering", dependencies: [
            "HealthStore",
            .product(name: "CloudKitSchema", package: "HealthCore"),
        ]),
        .executableTarget(name: "CloudKitSchemaGenerator", dependencies: ["CloudKitSchemaRendering"]),
        .testTarget(name: "HealthStoreTests", dependencies: ["HealthStore", "CloudKitSchemaRendering"]),
    ]
)
