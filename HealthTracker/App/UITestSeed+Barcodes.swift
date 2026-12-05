import Foundation
import HealthCore
import HealthStore
import SwiftData

/// Barcodes and pending scans for the barcode UI tests. Like the rest of
/// `UITestSeed`, honoured only with `AppStore.uiTestingArgument`.
extension UITestSeed {
    /// Kraft Only Peanuts peanut butter, which the bundled Canadian barcode
    /// file has. The stubbed scanner "finds" it on the Use Sample Barcode
    /// button.
    static let sampleBarcode = GTIN("068100084665")!
    /// A valid UPC-A that no bundled file has.
    static let unknownBarcode = GTIN("006200000017")!

    /// `-seed-pending-scans YES`: three scans in To Review. A correction for
    /// a peanut butter saved from the bundled data (the label says 190 kcal
    /// per 2 tbsp, 32 g, where the data says 600 kcal per 100 g), a new
    /// food's draft from an unknown barcode, and a scan another device
    /// never finished.
    static let pendingScansArgument = "-seed-pending-scans"

    @MainActor
    static func seedPendingScansIfRequested(_ container: ModelContainer, arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard arguments.contains(AppStore.uiTestingArgument), arguments.contains(pendingScansArgument) else { return }
        let context = container.mainContext
        let photos = LabelScanService.samplePhotos()
        let front = ScanPhotoData.jpeg(photos.front)
        let panel = ScanPhotoData.jpeg(photos.panel)

        if case .created(let peanutButter, _, _)? = BarcodeFoodStore.food(for: sampleBarcode, region: "CA", in: context) {
            let correction = PendingScan.queue(
                deviceID: "seeded-iphone", barcode: sampleBarcode, food: peanutButter,
                frontPhotoData: nil, panelPhotoData: panel, in: context
            )
            correction.begin()
            correction.finish(with: .draft(LabelDraftBuilder.build(from: ScannedLabel(
                name: "Peanut Butter",
                brand: "Kraft",
                basis: "Per 2 tbsp (32 g)",
                nutrients: [
                    .init(name: "Calories", amount: "190", unit: ""),
                    .init(name: "Fat", amount: "16", unit: "g"),
                    .init(name: "Carbohydrate", amount: "6", unit: "g"),
                    .init(name: "Protein", amount: "7", unit: "g"),
                    .init(name: "Sodium", amount: "0", unit: "mg"),
                ]
            ))))
        }

        let draft = PendingScan.queue(
            deviceID: "seeded-iphone", barcode: unknownBarcode,
            frontPhotoData: front, panelPhotoData: panel, in: context
        )
        draft.begin()
        draft.finish(with: .draft(LabelDraftBuilder.build(from: ScannedLabel(
            name: "Pineapple Passion Mango Cocktail",
            brand: "Dole",
            netQuantity: "340 mL",
            basis: "Per can (340 mL)",
            nutrients: [
                .init(name: "Calories", amount: "150", unit: ""),
                .init(name: "Fat", amount: "0", unit: "g"),
                .init(name: "Carbohydrate", amount: "35", unit: "g"),
                .init(name: "Sugars", amount: "33", unit: "g"),
                .init(name: "Protein", amount: "0.3", unit: "g"),
                .init(name: "Sodium", amount: "10", unit: "mg"),
            ]
        ))))

        // Left `waiting` by a device that hasn't run it: this one can't
        // until the user taps Rescan.
        PendingScan.queue(
            deviceID: "seeded-ipad", barcode: nil,
            frontPhotoData: front, panelPhotoData: panel, in: context
        )
        try? context.save()
    }
}
