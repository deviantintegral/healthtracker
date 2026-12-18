import Foundation
import HealthCore
import HealthStore
import SwiftData

/// Barcodes and pending scans for the barcode UI tests. Like the rest of
/// `UITestSeed`, honoured only with `AppStore.uiTestingArgument`.
extension UITestSeed {
    /// Kraft Only Peanuts peanut butter, which the bundled Canadian barcode
    /// file has. The stubbed scanner "finds" it on the Use Sample Barcode
    /// button, unless `-sample-barcode` names another code.
    static let peanutButterBarcode = GTIN("068100084665")!

    /// `-sample-barcode 016000163621`: the code Use Sample Barcode finds
    /// instead of the peanut butter, such as Fruity Cheerios, which both
    /// bundled files have.
    static let sampleBarcodeArgument = "-sample-barcode"

    /// The code the stubbed scanner's Use Sample Barcode button finds.
    static var sampleBarcode: GTIN {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains(AppStore.uiTestingArgument), let index = arguments.firstIndex(of: sampleBarcodeArgument),
              arguments.indices.contains(index + 1), let gtin = GTIN(arguments[index + 1])
        else { return peanutButterBarcode }
        return gtin
    }
    /// A valid UPC-A that no bundled file has.
    static let unknownBarcode = GTIN("006200000017")!

    /// `-seed-own-peanut-butter YES`: a hand-entered "Peanut Butter" by Kraft
    /// with no barcode, per 100 g and close to the sample product (600 kcal
    /// per 100 g), so Product Found lists it as a match.
    static let ownPeanutButterArgument = "-seed-own-peanut-butter"

    @MainActor
    static func seedOwnPeanutButterIfRequested(_ container: ModelContainer, arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard arguments.contains(AppStore.uiTestingArgument), arguments.contains(ownPeanutButterArgument) else { return }
        let context = container.mainContext
        context.insert(Food(
            name: "Peanut Butter",
            brand: "Kraft",
            labelBasis: .per100Grams,
            nutrients: NutrientValues([.energy: 600, .totalFat: 47, .totalCarbohydrate: 20, .protein: 27])
        ))
        try? context.save()
    }

    /// `-seed-pending-scans YES`: three scans in To Review. A correction for
    /// a peanut butter saved from the bundled data (the label says 250 kcal
    /// per 2 tbsp, 32 g, where the data says 600 kcal per 100 g), a new
    /// food's draft from an unknown barcode, and a scan another device
    /// never finished. A fourth, a correction for an almond butter whose
    /// label agrees with it, is cleared by the runner's first pass: To
    /// Review never lists it.
    static let pendingScansArgument = "-seed-pending-scans"

    @MainActor
    static func seedPendingScansIfRequested(_ container: ModelContainer, arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard arguments.contains(AppStore.uiTestingArgument), arguments.contains(pendingScansArgument) else { return }
        let context = container.mainContext
        let photos = LabelScanService.samplePhotos()
        let front = ScanPhotoData.jpeg(photos.front)
        let panel = ScanPhotoData.jpeg(photos.panel)

        if case .created(let peanutButter, _, _)? = BarcodeFoodStore.food(for: peanutButterBarcode, region: "CA", in: context) {
            let correction = PendingScan.queue(
                deviceID: "seeded-iphone", barcode: peanutButterBarcode, food: peanutButter,
                frontPhotoData: nil, panelPhotoData: panel, in: context
            )
            correction.begin()
            correction.finish(with: .draft(LabelDraftBuilder.build(from: ScannedLabel(
                name: "Peanut Butter",
                brand: "Kraft",
                basis: "Per 2 tbsp (32 g)",
                nutrients: [
                    .init(name: "Calories", amount: "250", unit: ""),
                    .init(name: "Fat", amount: "16", unit: "g"),
                    .init(name: "Carbohydrate", amount: "6", unit: "g"),
                    .init(name: "Protein", amount: "7", unit: "g"),
                    .init(name: "Sodium", amount: "0", unit: "mg"),
                ]
            ))))
        }

        // A check whose label agrees with the food: the food is built from
        // the same normalised label, so nothing differs. The runner clears
        // it when it starts, after this seed.
        let almondLabel = LabelDraftBuilder.build(from: ScannedLabel(
            name: "Almond Butter",
            brand: "Nuts to You",
            basis: "Per 2 tbsp (32 g)",
            nutrients: [
                .init(name: "Calories", amount: "200", unit: ""),
                .init(name: "Fat", amount: "18", unit: "g"),
                .init(name: "Carbohydrate", amount: "6", unit: "g"),
                .init(name: "Protein", amount: "7", unit: "g"),
                .init(name: "Sodium", amount: "0", unit: "mg"),
            ]
        ))
        if let basis = almondLabel.label.basis {
            let almondButter = Food(
                name: almondLabel.label.name,
                brand: almondLabel.label.brand,
                labelBasis: basis,
                servingSizes: almondLabel.label.servingSizes,
                nutrients: almondLabel.label.nutrients
            )
            context.insert(almondButter)
            let matching = PendingScan.queue(
                deviceID: "seeded-iphone", barcode: nil, food: almondButter,
                frontPhotoData: nil, panelPhotoData: panel, in: context
            )
            matching.begin()
            matching.finish(with: .draft(almondLabel))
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
