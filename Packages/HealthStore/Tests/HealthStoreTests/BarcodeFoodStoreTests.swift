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
        #expect(food.servingSizes == [ServingSize(name: "1 cup (27 g)", grams: 27, kind: .serving), ServingSize(name: "570 g", grams: 570, kind: .package)])
        #expect(food.nutrients == cheerios.nutrients)

        // Scanning it again, printed as an EAN-13, finds the same food.
        guard case .existing(let again) = lookUp(GTIN("0065633073296")!) else {
            Issue.record("Expected the existing food")
            return
        }
        #expect(again.persistentModelID == food.persistentModelID)
        #expect(try stored(Food.self).count == 1)
    }

    @Test func aNewFoodIsRecasedByDefaultAndTakesAnEditedNameAndBrand() throws {
        let shouting = BarcodeProduct(
            gtin: GTIN("4006381333931")!, name: "PEANUT BUTTER 1.5KG", brand: "KRAFT FOODS",
            labelBasis: .per100Grams, nutrients: NutrientValues([.energy: 590]), serving: nil, package: nil
        )
        let source = catalogue.source
        let loud = try BarcodeCatalogue(data: BarcodeFileWriter.write(region: "CA", source: source, products: [shouting, cheerios]))
        func make(_ gtin: GTIN, name: String? = nil, brand: String? = nil) throws -> Food {
            guard case .created(let food, _, _) = BarcodeFoodStore.food(for: gtin, region: "CA", name: name, brand: brand, in: context, catalogues: [loud]) else {
                throw CancellationError()
            }
            return food
        }
        let recased = try make(shouting.gtin)
        #expect(recased.name == "Peanut Butter 1.5kg")
        #expect(recased.brand == "Kraft Foods")
        #expect(recased.nutrients == shouting.nutrients)
        context.delete(recased)

        let named = try make(shouting.gtin, name: "  Smooth PB  ", brand: " Kraft ")
        #expect(named.name == "Smooth PB")
        #expect(named.brand == "Kraft")
        context.delete(named)

        let blank = try make(shouting.gtin, name: "   ", brand: "  ")
        #expect(blank.name == "Peanut Butter 1.5kg")
        #expect(blank.brand == nil)
        context.delete(blank)

        // The user's own food is returned untouched, whatever name is given.
        let mine = Food(name: "MY OWN")
        mine.barcode = cheerios.gtin.digits
        context.insert(mine)
        guard case .existing(let found) = BarcodeFoodStore.food(for: cheerios.gtin, region: "CA", name: "Other", brand: "Other", in: context, catalogues: [loud]) else {
            Issue.record("Expected the existing food")
            return
        }
        #expect(found === mine)
        #expect(found.name == "MY OWN")
        #expect(found.brand == nil)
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

    @Test func onlyAReadyCorrectionThatMatchesItsFoodClearsItself() throws {
        // Differs: kept.
        let (food, differing) = try correctionScan()
        #expect(!differing.clearIfLabelMatches(in: context))
        #expect(try stored(PendingScan.self).count == 1)

        // Agrees with the food: cleared, and not saved by the helper.
        let matching = PendingScan.queue(deviceID: "phone", barcode: cheerios.gtin, food: food, frontPhotoData: nil, panelPhotoData: Data([9]), in: context)
        matching.finish(with: .draft(LabelDraft(
            label: NormalizedLabel(name: "Cheerios", brand: "General Mills", basis: .per100Grams, nutrients: cheerios.nutrients),
            flags: []
        )))
        #expect(matching.correction?.clearsByItself == true)
        #expect(matching.clearIfLabelMatches(in: context))
        try context.save()
        #expect(try stored(PendingScan.self).count == 1)

        // Not ready, unreadable, or a new food's draft: kept.
        let waiting = PendingScan.queue(deviceID: "phone", barcode: cheerios.gtin, food: food, frontPhotoData: nil, panelPhotoData: Data([9]), in: context)
        #expect(!waiting.clearIfLabelMatches(in: context))
        let failed = PendingScan.queue(deviceID: "phone", barcode: cheerios.gtin, food: food, frontPhotoData: nil, panelPhotoData: Data([9]), in: context)
        failed.finish(with: .failed(message: "No model"))
        #expect(!failed.clearIfLabelMatches(in: context))
        let unreadable = PendingScan.queue(deviceID: "phone", barcode: cheerios.gtin, food: food, frontPhotoData: nil, panelPhotoData: Data([9]), in: context)
        unreadable.finish(with: .draft(LabelDraft(label: NormalizedLabel(name: "Cheerios", brand: nil, basis: nil, nutrients: NutrientValues([:])), flags: [])))
        #expect(!unreadable.clearIfLabelMatches(in: context))
        let newFood = PendingScan.queue(deviceID: "phone", barcode: nil, frontPhotoData: Data([1]), panelPhotoData: nil, in: context)
        newFood.finish(with: .draft(scannedLabel))
        #expect(!newFood.clearIfLabelMatches(in: context))
        try context.save()
        #expect(try stored(PendingScan.self).count == 5)
    }

    @Test func applyingACorrectionReplacesTheLabelAndUndoBringsTheScanBack() throws {
        let (food, scan) = try correctionScan()
        let undoManager = try undoably {
            #expect(scan.applyCorrection(thumbnailData: Data([7]), panelPhotoData: Data([8]), in: context) === food)
        }
        let corrected = try #require(try stored(Food.self).first)
        #expect(corrected.labelBasis == .serving(ServingSize(name: "1 cup (27 g)", grams: 27)))
        #expect(corrected.nutrients[.totalSugars] == 3)
        #expect(corrected.thumbnailData == Data([7]))
        #expect(corrected.panelPhotoData == Data([8]))
        #expect(corrected.barcode == "00065633073296")
        // The package size from the bundled data stays.
        #expect(corrected.servingSizes.contains(ServingSize(name: "570 g", grams: 570, kind: .package)))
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

    @Test func applyingAPartialScanKeepsUnreadNutrientsAndRecalculatesRecipes() throws {
        guard case .created(let food, _, _) = lookUp(cheerios.gtin) else { throw CancellationError() }
        // A recipe of 100 g of Cheerios: 480 mg sodium, 370 kcal.
        _ = try RecipeStore.save(
            nil, name: "Cereal bowl", servings: 1, cookedWeightGrams: nil, photo: nil, rating: nil,
            ingredients: [RecipeIngredientDraft(food: food, amount: .grams(100))], in: context
        )
        // The label read energy and sugars per 1 cup (30 g), and nothing else.
        let partial = LabelDraft(
            label: NormalizedLabel(
                name: "Cheerios", brand: "General Mills",
                basis: .serving(ServingSize(name: "1 cup (30 g)", grams: 30)),
                nutrients: NutrientValues([.energy: 150, .totalSugars: 3])
            ),
            flags: []
        )
        let scan = PendingScan.queue(deviceID: "phone", barcode: cheerios.gtin, food: food, frontPhotoData: nil, panelPhotoData: Data([9]), in: context)
        scan.finish(with: .draft(partial))
        try context.save()
        let correction = try #require(scan.correction)
        #expect(correction.nutrients.map(\.nutrient) == [.energy, .totalSugars])
        #expect(Set(correction.unread.map(\.nutrient)) == [.totalFat, .sodium, .totalCarbohydrate, .protein])

        let undoManager = try undoably {
            #expect(scan.applyCorrection(thumbnailData: nil, in: context) === food)
        }
        let corrected = try #require(try stored(Food.self).first { $0.name == "Cheerios" })
        #expect(corrected.labelBasis == .serving(ServingSize(name: "1 cup (30 g)", grams: 30)))
        #expect(corrected.nutrients[.energy] == 150)
        #expect(corrected.nutrients[.totalSugars] == 3)
        // Unread values are kept, per 30 g: 480 mg per 100 g is 144 mg.
        #expect(abs((corrected.nutrients[.sodium] ?? 0) - 144) < 0.0001)
        #expect(abs((corrected.nutrients[.protein] ?? 0) - 3.3) < 0.0001)
        #expect(corrected.servingSizes.contains(ServingSize(name: "1 cup (27 g)", grams: 27, kind: .serving)))
        #expect(corrected.servingSizes.contains(ServingSize(name: "570 g", grams: 570, kind: .package)))
        // The recipe is recalculated in the same edit: 100 g is now 500 kcal,
        // with the same sodium.
        let bowl = try #require(try stored(Food.self).first { $0.name == "Cereal bowl" })
        #expect(abs((bowl.nutrients[.energy] ?? 0) - 500) < 0.001)
        #expect(abs((bowl.nutrients[.sodium] ?? 0) - 480) < 0.001)

        undoManager.undo()
        let restored = try #require(try stored(Food.self).first { $0.name == "Cheerios" })
        #expect(restored.nutrients == cheerios.nutrients)
        let bowlBack = try #require(try stored(Food.self).first { $0.name == "Cereal bowl" })
        #expect(abs((bowlBack.nutrients[.energy] ?? 0) - 370) < 0.001)
        #expect(try stored(PendingScan.self).count == 1)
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
            scan.resolve(with: saved, barcode: scan.gtin, in: context)
        }
        #expect(try stored(Food.self).first?.barcode == gtin.digits)
        #expect(try stored(PendingScan.self).isEmpty)
        #expect(BarcodeFoodStore.existingFood(for: gtin, in: context)?.name == "Cheerios")
    }

    /// A barcode the user removed in the review stays off the new food.
    @Test func aBarcodeRemovedInTheReviewIsntKept() throws {
        let photoCode = try #require(GTIN("4006381333931"))
        let scan = PendingScan.queue(deviceID: "phone", barcode: nil, frontPhotoData: Data([1]), panelPhotoData: Data([2]), in: context)
        scan.finish(with: .draft(scannedLabel), photoBarcode: photoCode)
        try context.save()

        let saved = Food(name: "Pencils")
        _ = try undoably {
            context.insert(saved)
            scan.resolve(with: saved, barcode: nil, in: context)
        }
        #expect(saved.barcode == nil)
        #expect(BarcodeFoodStore.existingFood(for: photoCode, in: context) == nil)
    }

    /// A misread barcode corrected in the review is the one the food keeps.
    @Test func aBarcodeCorrectedInTheReviewIsTheOneKept() throws {
        let misread = try #require(GTIN("4006381333931"))
        let scan = PendingScan.queue(deviceID: "phone", barcode: misread, frontPhotoData: nil, panelPhotoData: Data([2]), in: context)
        scan.finish(with: .draft(scannedLabel))
        try context.save()

        let saved = Food(name: "Cheerios")
        let undoManager = try undoably {
            context.insert(saved)
            scan.resolve(with: saved, barcode: cheerios.gtin, in: context)
        }
        #expect(BarcodeFoodStore.existingFood(for: cheerios.gtin, in: context)?.name == "Cheerios")
        #expect(BarcodeFoodStore.existingFood(for: misread, in: context) == nil)

        // One undo takes the food away and brings the scan back as it was.
        undoManager.undo()
        #expect(try stored(Food.self).isEmpty)
        #expect(try stored(PendingScan.self).first?.gtin == misread)
    }

    /// Product Found's optional front photo goes on the new food, and on a
    /// food the user picks instead only when it has none.
    @Test func aFrontPhotoGoesOnTheFoodWithoutReplacingOne() throws {
        let photo = Data([1, 2, 3])
        guard case .created(let created, _, _) = BarcodeFoodStore.food(
            for: cheerios.gtin, region: "CA", thumbnailData: photo, in: context, catalogues: [catalogue]) else {
            Issue.record("Expected a new food")
            return
        }
        #expect(created.thumbnailData == photo)
        // Finding it again never touches its photo.
        _ = BarcodeFoodStore.food(for: cheerios.gtin, region: "CA", thumbnailData: Data([9]), in: context, catalogues: [catalogue])
        #expect(created.thumbnailData == photo)

        let gtin = try #require(GTIN("4006381333931"))
        let plain = Food(name: "Pencils", nutrients: NutrientValues([.energy: 10]))
        context.insert(plain)
        BarcodeFoodStore.useExisting(plain, for: gtin, thumbnailData: photo, in: context)
        #expect(plain.barcode == gtin.digits)
        #expect(plain.thumbnailData == photo)
        #expect(plain.nutrients == NutrientValues([.energy: 10]))
        BarcodeFoodStore.useExisting(plain, for: gtin, thumbnailData: Data([9]), in: context)
        #expect(plain.thumbnailData == photo)
        BarcodeFoodStore.useExisting(plain, for: gtin, thumbnailData: nil, in: context)
        #expect(plain.thumbnailData == photo)
    }

    /// A barcode found in a skipped scan's photos is kept on the scan, but
    /// never replaces a scanned barcode or goes on a correction.
    @Test func aPhotoBarcodeIsKeptOnlyOnADraftWithoutOne() throws {
        let photoCode = try #require(GTIN("4006381333931"))
        let skipped = PendingScan.queue(deviceID: "phone", barcode: nil, frontPhotoData: Data([1]), panelPhotoData: Data([2]), in: context)
        skipped.finish(with: .draft(scannedLabel), photoBarcode: photoCode)
        #expect(skipped.gtin == photoCode)

        let scanned = PendingScan.queue(deviceID: "phone", barcode: cheerios.gtin, frontPhotoData: Data([1]), panelPhotoData: nil, in: context)
        scanned.finish(with: .draft(scannedLabel), photoBarcode: photoCode)
        #expect(scanned.gtin == cheerios.gtin)

        let correction = PendingScan.queue(deviceID: "phone", barcode: nil, food: Food(name: "Cheerios"), frontPhotoData: nil, panelPhotoData: Data([2]), in: context)
        correction.finish(with: .draft(scannedLabel), photoBarcode: photoCode)
        #expect(correction.barcode == nil)
    }

    /// Saving a new food from a scan whose barcode another food has keeps
    /// the barcode on that food only; using that food resolves cleanly.
    @Test func aNewFoodIsSavedWithoutABarcodeAnotherFoodHas() throws {
        let existing = Food(name: "Cheerios")
        existing.barcode = cheerios.gtin.digits
        context.insert(existing)
        let first = PendingScan.queue(deviceID: "phone", barcode: nil, frontPhotoData: Data([1]), panelPhotoData: Data([2]), in: context)
        first.finish(with: .draft(scannedLabel), photoBarcode: cheerios.gtin)
        let second = PendingScan.queue(deviceID: "phone", barcode: nil, frontPhotoData: Data([1]), panelPhotoData: Data([2]), in: context)
        second.finish(with: .draft(scannedLabel), photoBarcode: cheerios.gtin)
        try context.save()

        let saved = Food(name: "Cheerios (scanned)")
        _ = try undoably {
            context.insert(saved)
            first.resolve(with: saved, barcode: first.gtin, in: context)
        }
        _ = try undoably { second.resolve(with: existing, barcode: second.gtin, in: context) }
        let foods = try stored(Food.self)
        #expect(foods.first { $0.name == "Cheerios (scanned)" }?.barcode == nil)
        #expect(foods.first { $0.name == "Cheerios" }?.barcode == cheerios.gtin.digits)
        #expect(try stored(PendingScan.self).isEmpty)
    }

    @Test func keepGivesABarcodeOnlyToAFoodWithoutOneWhenNoOtherFoodHasIt() throws {
        let other = try #require(GTIN("4006381333931"))
        let food = Food(name: "Cheerios")
        context.insert(food)
        #expect(BarcodeFoodStore.keep(cheerios.gtin, on: food, in: context))
        #expect(food.barcode == cheerios.gtin.digits)
        #expect(!BarcodeFoodStore.keep(other, on: food, in: context))
        #expect(food.barcode == cheerios.gtin.digits)

        let second = Food(name: "Cheerios again")
        context.insert(second)
        #expect(!BarcodeFoodStore.keep(cheerios.gtin, on: second, in: context))
        #expect(second.barcode == nil)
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
