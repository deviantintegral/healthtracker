import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

/// Foods from barcodes (`BarcodeFoodStore`) and the pending label scans that
/// check them or draft new ones.
@MainActor
struct BarcodeFoodStoreTests {
    private let context: ModelContext
    private let catalogue: BarcodeCatalogue

    /// A Canadian product as Open Food Facts lists it, per 100 g.
    private let cheerios = BarcodeProduct(
        gtin: GTIN("065633073296")!,
        name: "Cheerios",
        brand: "General Mills",
        labelBasis: .per100Grams,
        nutrients: NutrientValues([.energy: 370, .totalFat: 7.4, .totalCarbohydrate: 74, .totalSugars: 3.7, .protein: 11, .sodium: 480]),
        serving: ServingSize(name: "1 cup (27 g)", grams: 27),
        package: ServingSize(name: "570 g", grams: 570)
    )

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
        let source = BarcodeSourceInfo(
            id: "openFoodFacts", name: "Open Food Facts", publisher: "Open Food Facts contributors", version: "2026-12-04",
            homepage: "https://world.openfoodfacts.org", licenceName: "ODbL 1.0", licenceURL: "https://opendatacommons.org/licenses/odbl/1-0/",
            attribution: "Open Food Facts", endorsement: "Not endorsed.", files: []
        )
        catalogue = try BarcodeCatalogue(data: BarcodeFileWriter.write(region: "CA", source: source, products: [cheerios]))
    }

    private func undoably(_ body: () throws -> Void) throws -> UndoManager {
        let undoManager = UndoManager()
        undoManager.groupsByEvent = false
        undoManager.beginUndoGrouping()
        defer { undoManager.endUndoGrouping() }
        try context.edit(undoManager: undoManager, body)
        return undoManager
    }

    private func stored<M: PersistentModel>(_ type: M.Type) throws -> [M] {
        try ModelContext(context.container).fetch(FetchDescriptor<M>())
    }

    private func lookUp(_ gtin: GTIN) -> BarcodeFoodStore.Match? {
        BarcodeFoodStore.food(for: gtin, region: "CA", in: context, catalogues: [catalogue])
    }

    // MARK: Barcode foods

    @Test func aBundledBarcodeMakesAFoodOnceThenReusesIt() throws {
        guard case .created(let food, let product, let source) = lookUp(cheerios.gtin) else {
            Issue.record("Expected a new food")
            return
        }
        try context.save()
        #expect(product == cheerios)
        #expect(source.id == "openFoodFacts")
        #expect(food.name == "Cheerios")
        #expect(food.brand == "General Mills")
        #expect(food.barcode == "00065633073296")
        #expect(food.labelBasis == .per100Grams)
        #expect(food.servingSizes == [ServingSize(name: "1 cup (27 g)", grams: 27), ServingSize(name: "570 g", grams: 570)])
        #expect(food.nutrients == cheerios.nutrients)

        // Scanning it again, printed as an EAN-13, finds the same food.
        guard case .existing(let again) = lookUp(GTIN("0065633073296")!) else {
            Issue.record("Expected the existing food")
            return
        }
        #expect(again.persistentModelID == food.persistentModelID)
        #expect(try stored(Food.self).count == 1)
    }

    @Test func theUsersOwnFoodWinsAndTheOldestOfDuplicatesIsUsed() throws {
        let edited = Food(name: "My Cheerios", nutrients: NutrientValues([.energy: 100]))
        edited.barcode = cheerios.gtin.digits
        edited.createdAt = .now.addingTimeInterval(-60)
        let syncedCopy = Food(name: "Cheerios (other device)")
        syncedCopy.barcode = cheerios.gtin.digits
        context.insert(syncedCopy)
        context.insert(edited)
        try context.save()

        guard case .existing(let food) = lookUp(cheerios.gtin) else {
            Issue.record("Expected the user's food")
            return
        }
        #expect(food.name == "My Cheerios")
    }

    @Test func anUnknownBarcodeIsAMissAndChangesNothing() throws {
        #expect(lookUp(GTIN("4006381333931")!) == nil)
        try context.save()
        #expect(try stored(Food.self).isEmpty)
    }

    @Test func undoRemovesAFoodMadeFromABarcodeAndItsScan() throws {
        let undoManager = try undoably {
            guard case .created(let food, _, _) = lookUp(cheerios.gtin) else { return }
            PendingScan.queue(deviceID: "phone", barcode: cheerios.gtin, food: food, frontPhotoData: nil, panelPhotoData: Data([1, 2, 3]), in: context)
        }
        #expect(try stored(Food.self).count == 1)
        #expect(try stored(PendingScan.self).first?.isCorrection == true)

        undoManager.undo()
        #expect(try stored(Food.self).isEmpty)
        #expect(try stored(PendingScan.self).isEmpty)
    }

    // MARK: Pending scans

    /// The Cheerios label as scanned: per serving, with more sugar than the
    /// database has.
    private var scannedLabel: LabelDraft {
        LabelDraft(
            label: NormalizedLabel(
                name: "Cheerios", brand: "General Mills",
                basis: .serving(ServingSize(name: "1 cup (27 g)", grams: 27)),
                nutrients: NutrientValues([.energy: 100, .totalFat: 2, .totalCarbohydrate: 20, .totalSugars: 3, .protein: 3, .sodium: 130])
            ),
            flags: []
        )
    }

    private func correctionScan() throws -> (Food, PendingScan) {
        guard case .created(let food, _, _) = lookUp(cheerios.gtin) else { throw CancellationError() }
        let scan = PendingScan.queue(deviceID: "phone", barcode: cheerios.gtin, food: food, frontPhotoData: nil, panelPhotoData: Data([9]), in: context)
        scan.begin()
        scan.finish(with: .draft(scannedLabel))
        try context.save()
        return (food, scan)
    }

    @Test func aFinishedCorrectionListsWhatTheScanWouldChange() throws {
        let (_, scan) = try correctionScan()
        #expect(scan.state == .ready)
        let correction = try #require(scan.correction)
        #expect(correction.nutrients.map(\.nutrient) == [.totalSugars])
        #expect(correction.newServings.isEmpty)
    }

    @Test func applyingACorrectionReplacesTheLabelAndUndoBringsTheScanBack() throws {
        let (food, scan) = try correctionScan()
        let undoManager = try undoably {
            #expect(scan.applyCorrection(thumbnailData: Data([7]), in: context) === food)
        }
        let corrected = try #require(try stored(Food.self).first)
        #expect(corrected.labelBasis == .serving(ServingSize(name: "1 cup (27 g)", grams: 27)))
        #expect(corrected.nutrients[.totalSugars] == 3)
        #expect(corrected.thumbnailData == Data([7]))
        #expect(corrected.barcode == "00065633073296")
        // The package size from the bundled data stays.
        #expect(corrected.servingSizes.contains(ServingSize(name: "570 g", grams: 570)))
        #expect(try stored(PendingScan.self).isEmpty)

        undoManager.undo()
        let restored = try #require(try stored(Food.self).first)
        #expect(restored.labelBasis == .per100Grams)
        #expect(restored.nutrients == cheerios.nutrients)
        let scanBack = try #require(try stored(PendingScan.self).first)
        #expect(scanBack.panelPhotoData == Data([9]))
        #expect(scanBack.food?.persistentModelID == restored.persistentModelID)
        #expect(scanBack.draft == scannedLabel)
    }

    @Test func aDraftsFoodTakesItsBarcodeAndAFailedScanCanRunAgain() throws {
        let gtin = GTIN("4006381333931")!
        let scan = PendingScan.queue(deviceID: "phone", barcode: gtin, frontPhotoData: Data([1]), panelPhotoData: Data([2]), in: context)
        #expect(!scan.isCorrection)
        #expect(scan.runs(on: "phone"))
        scan.begin()
        scan.finish(with: .failed(message: "No model"))
        #expect(scan.state == .failed)
        scan.rescan(on: "mac")
        #expect(scan.state == .waiting)
        #expect(scan.result == nil)
        #expect(scan.runs(on: "mac"))
        scan.finish(with: .draft(scannedLabel))
        try context.save()

        let saved = Food(name: "Cheerios")
        _ = try undoably {
            context.insert(saved)
            scan.resolve(with: saved, in: context)
        }
        #expect(try stored(Food.self).first?.barcode == gtin.digits)
        #expect(try stored(PendingScan.self).isEmpty)
        #expect(BarcodeFoodStore.existingFood(for: gtin, in: context)?.name == "Cheerios")
    }

    @Test func deletingAFoodDeletesItsCorrectionsAndUndoRestoresBoth() throws {
        let (food, _) = try correctionScan()
        let undoManager = try undoably {
            RecipeStore.delete([food], in: context)
        }
        #expect(try stored(Food.self).isEmpty)
        #expect(try stored(PendingScan.self).isEmpty)

        undoManager.undo()
        let restored = try #require(try stored(Food.self).first)
        #expect(restored.barcode == "00065633073296")
        #expect(try stored(PendingScan.self).first?.food?.persistentModelID == restored.persistentModelID)
    }

    @Test func mergingMovesBarcodesAndCorrectionsToTheKeptFood() throws {
        let (scanned, _) = try correctionScan()
        let kept = Food(name: "Cheerios cereal", brand: "General Mills", nutrients: NutrientValues([.energy: 370]))
        context.insert(kept)
        try context.save()

        Food.merge(FoodMerge(keeping: kept, merging: [scanned]), in: context)
        try context.save()
        let food = try #require(try stored(Food.self).first)
        #expect(try stored(Food.self).count == 1)
        #expect(food.barcode == "00065633073296")
        #expect(try stored(PendingScan.self).first?.food?.persistentModelID == food.persistentModelID)
    }
}
