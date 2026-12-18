import Foundation
import Testing
@testable import HealthCore

/// GTIN normalisation, the barcode file lookup and the scan-versus-food
/// comparison.
struct BarcodeTests {
    // MARK: GTIN

    @Test func everyPrintedFormNormalisesToTheSameGTIN() throws {
        // The UPC-A example from GS1's documentation, as UPC-A, EAN-13 and
        // GTIN-14.
        let upcA = try #require(GTIN("036000291452"))
        #expect(upcA.digits == "00036000291452")
        #expect(GTIN("0036000291452") == upcA)
        #expect(GTIN("00036000291452", symbology: .gtin14) == upcA)
        #expect(GTIN("0 36000 29145 2") == upcA)
        #expect(upcA.displayCode == "036000291452")

        let ean13 = try #require(GTIN("4006381333931", symbology: .ean13))
        #expect(ean13.digits == "04006381333931")
        #expect(ean13.displayCode == "4006381333931")

        let ean8 = try #require(GTIN("96385074", symbology: .ean8))
        #expect(ean8.digits == "00000096385074")
        #expect(ean8.displayCode == "96385074")
    }

    @Test func upcEExpandsToItsUPCA() throws {
        // 0425261 + check 4 expands to 042100005264.
        #expect(GTIN("04252614", symbology: .upcE)?.digits == "00042100005264")
        #expect(GTIN("425261", symbology: .upcE)?.digits == "00042100005264")
        // A reader that reports it already expanded to UPC-A.
        #expect(GTIN("042100005264", symbology: .upcE)?.digits == "00042100005264")
        // Each final-digit rule.
        #expect(GTIN.expandUPCE(numberSystem: "0", body: "123450") == "012000003455")
        #expect(GTIN.expandUPCE(numberSystem: "0", body: "123453") == "012300000451")
        #expect(GTIN.expandUPCE(numberSystem: "0", body: "123454") == "012340000053")
        #expect(GTIN.expandUPCE(numberSystem: "0", body: "123457") == "012345000072")
        // A wrong check digit, and number systems without a UPC-E form.
        #expect(GTIN("04252615", symbology: .upcE) == nil)
        #expect(GTIN.expandUPCE(numberSystem: "2", body: "123457") == nil)
    }

    @Test func badCodesAreNotGTINs() {
        #expect(GTIN("036000291453") == nil)  // check digit
        #expect(GTIN("12345") == nil)
        #expect(GTIN("123456") == nil)  // six digits only as a UPC-E
        #expect(GTIN("12345678901") == nil)
        #expect(GTIN("036000A91452") == nil)
        #expect(GTIN("") == nil)
    }

    @Test func inStoreCodesAreRestricted() throws {
        func gtin(_ payload: String) throws -> GTIN {
            try #require(GTIN(payload + String(GTIN.checkDigit(for: payload)!)))
        }
        // UPC number system 2 (variable weight), 4 (in-store), EAN 20–29.
        #expect(try gtin("21234567890").isRestrictedCirculation)
        #expect(try gtin("41234567890").isRestrictedCirculation)
        #expect(try gtin("290123456789").isRestrictedCirculation)
        #expect(try gtin("0212345").isRestrictedCirculation)
        #expect(try !gtin("06700000411").isRestrictedCirculation)
        #expect(try !gtin("590123412345").isRestrictedCirculation)
        #expect(try !gtin("9638507").isRestrictedCirculation)
    }

    // MARK: Barcode files

    private func product(_ code: String, name: String) -> BarcodeProduct {
        BarcodeProduct(
            gtin: GTIN(code)!,
            name: name,
            brand: "Brand",
            labelBasis: .per100Grams,
            nutrients: NutrientValues([.energy: 100]),
            serving: ServingSize(name: "1 cup (30 g)", grams: 30)
        )
    }

    private func file(region: String, products: [BarcodeProduct], productsPerBlock: Int? = nil) throws -> Data {
        let source = BarcodeSourceInfo(
            id: "test", name: "Test", publisher: "Tests", version: "1", homepage: "https://example.com",
            licenceName: "Test", licenceURL: "https://example.com", attribution: "Test", endorsement: "None", files: []
        )
        if let productsPerBlock {
            return try BarcodeFileWriter.writeBlocks(region: region, source: source, products: products, productsPerBlock: productsPerBlock)
        }
        return try BarcodeFileWriter.write(region: region, source: source, products: products)
    }

    @Test func theWriterIsDeterministicAndRejectsDuplicates() throws {
        let line = BarcodeFileWriter.line(for: BarcodeProduct(
            gtin: GTIN("067000004117")!, name: "Juice \"Pure\"", brand: "Brand", labelBasis: .per100Milliliters,
            nutrients: NutrientValues([.energy: 44, .totalSugars: 9.7]),
            serving: ServingSize(name: "1 can (340 mL)", milliliters: 340)
        ))
        #expect(line == #"{"c":"00067000004117","n":"Juice \"Pure\"","b":"Brand","u":"ml","v":{"energy":44,"totalSugars":9.7},"s":["1 can (340 mL)",340]}"#)
        #expect(throws: BarcodeFileWriter.DuplicateGTIN(gtin: GTIN("036000291452")!)) {
            try file(region: "CA", products: [product("036000291452", name: "A"), product("0036000291452", name: "B")])
        }
    }

    @Test func aLookupFindsEveryProductAndNothingElse() throws {
        let products = [
            product("036000291452", name: "A"),
            product("4006381333931", name: "B"),
            product("96385074", name: "C"),
            product("067000004117", name: "D"),
            product("0064200116459", name: "E"),
        ]
        let catalogue = try BarcodeCatalogue(data: file(region: "CA", products: products))
        #expect(catalogue.count == 5)
        #expect(catalogue.region == "CA")
        for product in products {
            #expect(catalogue.product(for: product.gtin) == product)
        }
        #expect(catalogue.product(for: GTIN("5901234123457")!) == nil)
        #expect(try catalogue.allProducts().map(\.name) == ["C", "A", "E", "D", "B"])
    }

    /// The device region's file first; a region without a file uses the
    /// Canadian file first. A code in both files resolves to the first
    /// file searched, one in either file resolves to it, and one in neither
    /// to nothing.
    @Test func aLookupSearchesTheRegionsOwnFileFirst() throws {
        let both = "016000163621"
        let canada = try BarcodeCatalogue(data: file(region: "CA", products: [product(both, name: "Canadian"), product("068100084665", name: "Only CA")]))
        let usa = try BarcodeCatalogue(
            data: file(region: "US", products: [product(both, name: "American"), product("4006381333931", name: "Only US")], productsPerBlock: 1)
        )
        for catalogues in [[canada, usa], [usa, canada]] {
            #expect(BarcodeCatalogue.searchOrder(region: "US", in: catalogues).map(\.region) == ["US", "CA"])
            #expect(BarcodeCatalogue.searchOrder(region: "ca", in: catalogues).map(\.region) == ["CA", "US"])
            #expect(BarcodeCatalogue.searchOrder(region: "FR", in: catalogues).map(\.region) == ["CA", "US"])
            #expect(BarcodeCatalogue.searchOrder(region: nil, in: catalogues).map(\.region) == ["CA", "US"])

            let gtin = GTIN(both)!
            #expect(BarcodeCatalogue.product(for: gtin, region: "US", in: catalogues)?.product.name == "American")
            #expect(BarcodeCatalogue.product(for: gtin, region: "CA", in: catalogues)?.product.name == "Canadian")
            #expect(BarcodeCatalogue.product(for: gtin, region: "FR", in: catalogues)?.product.name == "Canadian")
            #expect(BarcodeCatalogue.products(for: gtin, region: "US", in: catalogues).map(\.product.name) == ["American", "Canadian"])

            // A food saved from the US file, viewed on a Canadian device,
            // is still credited to the US file; a renamed one falls back
            // to the search order.
            #expect(BarcodeCatalogue.origin(of: gtin, named: "American", region: "CA", in: catalogues)?.catalogue.region == "US")
            #expect(BarcodeCatalogue.origin(of: gtin, named: "Canadian", region: "US", in: catalogues)?.catalogue.region == "CA")
            #expect(BarcodeCatalogue.origin(of: gtin, named: "My cereal", region: "CA", in: catalogues)?.catalogue.region == "CA")
            // Names compare without regard to case, so a food saved with the
            // re-cased name (or the old all-caps one) finds its product.
            #expect(BarcodeCatalogue.origin(of: gtin, named: "AMERICAN", region: "CA", in: catalogues)?.catalogue.region == "US")
            #expect(BarcodeCatalogue.origin(of: gtin, named: "canadian", region: "US", in: catalogues)?.catalogue.region == "CA")
            for region in ["US", "CA", "FR"] {
                #expect(BarcodeCatalogue.product(for: GTIN("4006381333931")!, region: region, in: catalogues)?.catalogue.region == "US")
                #expect(BarcodeCatalogue.product(for: GTIN("068100084665")!, region: region, in: catalogues)?.catalogue.region == "CA")
                #expect(BarcodeCatalogue.product(for: GTIN("5901234123457")!, region: region, in: catalogues) == nil)
            }
        }
    }

    /// A GTIN-14 from a 13-digit payload, with its check digit.
    private func code(_ payload: String) -> String {
        payload + "\(GTIN.checkDigit(for: payload)!)"
    }

    /// Format 2: compressed blocks with an index. Every product is found,
    /// whichever block holds it, and codes before, between and after the
    /// blocks are misses.
    @Test(arguments: [1, 2, 3, 256])
    func aBlockedFileFindsEveryProduct(productsPerBlock: Int) throws {
        let products = (0..<40).map { index in
            product(code("0123456" + String(1_000_100 + index * 7).dropFirst()), name: "Product \(index)")
        }
        let data = try file(region: "US", products: products.reversed(), productsPerBlock: productsPerBlock)
        #expect(try file(region: "US", products: products, productsPerBlock: productsPerBlock) == data, "not deterministic")
        let catalogue = try BarcodeCatalogue(data: data)
        #expect(catalogue.header.formatVersion == 2)
        #expect(catalogue.header.blocks == (40 + productsPerBlock - 1) / productsPerBlock)
        #expect(catalogue.count == 40)
        #expect(catalogue.blockFirstGTINs.count == catalogue.header.blocks)
        for product in products {
            #expect(catalogue.product(for: product.gtin) == product)
        }
        // Before the first, between two, and after the last.
        for payload in ["0123456000000", "0123456000101", "0123456999999"] {
            let gtin = try #require(GTIN(code(payload)))
            #expect(catalogue.product(for: gtin) == nil, "\(gtin)")
        }
        #expect(try catalogue.allProducts() == products)
    }

    @Test func anEmptyOrDamagedBlockedFile() throws {
        let empty = try BarcodeCatalogue(data: file(region: "US", products: [], productsPerBlock: 256))
        #expect(empty.count == 0)
        #expect(empty.product(for: GTIN("4006381333931")!) == nil)

        let data = try file(region: "US", products: [product("4006381333931", name: "B")], productsPerBlock: 256)
        let damaged = try BarcodeCatalogue(data: data.prefix(data.count - 4))
        #expect(damaged.product(for: GTIN("4006381333931")!) == nil)
        #expect(throws: BarcodeCatalogueError.badIndex) {
            try BarcodeCatalogue(data: data.prefix(data.firstIndex(of: 0x0A)! + 5))
        }
    }

    @Test func aFileWithTheWrongCountIsRejected() throws {
        var text = String(decoding: try file(region: "CA", products: [product("036000291452", name: "A")]), as: UTF8.self)
        text = text.replacingOccurrences(of: "\"count\":1", with: "\"count\":2")
        #expect(throws: BarcodeCatalogueError.countMismatch(expected: 2, found: 1)) {
            try BarcodeCatalogue(data: Data(text.utf8))
        }
    }

    @Test func productsRoundTripWithTheirBasis() throws {
        let juice = BarcodeProduct(
            gtin: GTIN("067000004117")!, name: "Juice", labelBasis: .per100Milliliters,
            nutrients: NutrientValues([.energy: 44, .totalSugars: 9.7]),
            serving: ServingSize(name: "1 can (340 mL)", milliliters: 340),
            package: ServingSize(name: "340 mL", milliliters: 340)
        )
        let decoded = try JSONDecoder().decode(BarcodeProduct.self, from: JSONEncoder().encode(juice))
        #expect(decoded == juice)
        #expect(decoded.servingSizes.count == 2)
    }

    // MARK: Corrections

    /// Cheerios as a barcode database lists it (per 100 g, with the label's
    /// serving), and as a Canadian label states it.
    private let databaseCheerios = FoodMatchDescription(
        name: "Cheerios", brand: "General Mills", labelBasis: .per100Grams,
        servingSizes: [ServingSize(name: "1 cup (27 g)", grams: 27)],
        nutrients: NutrientValues([.energy: 379, .totalFat: 6.9, .totalCarbohydrate: 75.9, .totalSugars: 3.4, .protein: 10.3, .sodium: 552])
    )

    @Test func aMatchingLabelOffersNothing() {
        let scanned = FoodMatchDescription(
            name: "Cheerios", brand: "General Mills",
            labelBasis: .serving(ServingSize(name: "1 cup (27 g)", grams: 27)),
            nutrients: NutrientValues([.energy: 100, .totalFat: 2, .totalCarbohydrate: 20, .totalSugars: 1, .protein: 3, .sodium: 150])
        )
        let correction = LabelCorrection.compare(food: databaseCheerios, scanned: scanned)
        #expect(correction.isEmpty)
        #expect(correction.comparedPer == .grams(100))
    }

    @Test func differencesBeyondRoundingAreListed() {
        // A reformulated box: more sugar, a new serving, fibre added, and
        // no sodium found.
        let scanned = FoodMatchDescription(
            name: "Cheerios", brand: "General Mills",
            labelBasis: .serving(ServingSize(name: "1 cup (30 g)", grams: 30)),
            nutrients: NutrientValues([.energy: 114, .totalFat: 2, .totalCarbohydrate: 23, .totalSugars: 3, .protein: 3, .dietaryFiber: 3])
        )
        let correction = LabelCorrection.compare(food: databaseCheerios, scanned: scanned)
        #expect(!correction.isEmpty)
        #expect(correction.nutrients.map(\.nutrient) == [.dietaryFiber, .totalSugars])
        let sugars = correction.nutrients.first { $0.nutrient == .totalSugars }
        #expect(sugars?.current == 3.4)
        #expect(abs((sugars?.scanned ?? 0) - 10) < 0.001)
        // Sodium wasn't read: it's kept, not offered as a change.
        #expect(correction.unread == [LabelCorrection.NutrientDifference(nutrient: .sodium, current: 552, scanned: nil)])
        #expect(correction.newServings == [ServingSize(name: "1 cup (30 g)", grams: 30)])
        #expect(correction.canApply)
    }

    @Test func applyingKeepsUnreadNutrientsOnTheScannedBasis() throws {
        // Per 100 g in the database, per 30 g serving on the label, which
        // didn't read sodium.
        let scanned = FoodMatchDescription(
            name: "Cheerios", brand: "General Mills",
            labelBasis: .serving(ServingSize(name: "1 cup (30 g)", grams: 30)),
            nutrients: NutrientValues([.energy: 114, .totalFat: 2, .totalCarbohydrate: 23, .totalSugars: 3, .protein: 3, .dietaryFiber: 3])
        )
        let applied = try #require(LabelCorrection.applying(scanned, to: databaseCheerios))
        #expect(applied.basis == scanned.labelBasis)
        // 552 mg per 100 g is 165.6 mg per 30 g.
        #expect(abs((applied.nutrients[.sodium] ?? 0) - 165.6) < 0.0001)
        // Every value the scan read is used as read.
        for nutrient in scanned.nutrients.knownNutrients {
            #expect(applied.nutrients[nutrient] == scanned.nutrients[nutrient])
        }
        #expect(applied.nutrients.knownNutrients.count == 7)
        // The food's serving stays; the new basis serving isn't listed twice.
        #expect(applied.servingSizes == [ServingSize(name: "1 cup (27 g)", grams: 27)])
        // Logging 100 g of the applied food gives back the database's sodium.
        let factor = try ServingScaler.factor(for: .grams(100), basis: applied.basis, servings: applied.servingSizes)
        #expect(abs((applied.nutrients.scaled(by: factor)[.sodium] ?? 0) - 552) < 0.0001)
    }

    @Test func applyingAPer100GramLabelToAServingFoodKeepsItsServing() throws {
        let food = FoodMatchDescription(
            name: "Peanut Butter", labelBasis: .serving(ServingSize(name: "2 tbsp (32 g)", grams: 32)),
            servingSizes: [ServingSize(name: "750 g", grams: 750)],
            nutrients: NutrientValues([.energy: 190, .dietaryFiber: 2, .iron: 0.6])
        )
        let scanned = FoodMatchDescription(
            name: "Peanut Butter", labelBasis: .per100Grams,
            nutrients: NutrientValues([.energy: 600, .iron: 2])
        )
        let applied = try #require(LabelCorrection.applying(scanned, to: food))
        #expect(applied.basis == .per100Grams)
        #expect(applied.nutrients[.energy] == 600)
        #expect(applied.nutrients[.iron] == 2)
        // 2 g per 32 g is 6.25 g per 100 g.
        #expect(abs((applied.nutrients[.dietaryFiber] ?? 0) - 6.25) < 0.0001)
        #expect(applied.servingSizes == [ServingSize(name: "2 tbsp (32 g)", grams: 32), ServingSize(name: "750 g", grams: 750)])
    }

    @Test func applyingTheSameBasisKeepsUnreadValuesAsTheyAre() throws {
        let scanned = FoodMatchDescription(
            name: "Cheerios", labelBasis: .per100Grams,
            nutrients: NutrientValues([.energy: 370, .totalSugars: 10])
        )
        let applied = try #require(LabelCorrection.applying(scanned, to: databaseCheerios))
        #expect(applied.nutrients[.energy] == 370)
        #expect(applied.nutrients[.totalSugars] == 10)
        #expect(applied.nutrients[.sodium] == 552)
        #expect(applied.nutrients[.protein] == 10.3)
        #expect(applied.servingSizes == databaseCheerios.servingSizes)
    }

    @Test func aServingWithoutAWeightConvertsThroughTheFoodsServingOfThatName() throws {
        let food = FoodMatchDescription(
            name: "Milk", labelBasis: .per100Milliliters,
            servingSizes: [ServingSize(name: "1 cup", milliliters: 250)],
            nutrients: NutrientValues([.energy: 42, .calcium: 120])
        )
        let scanned = FoodMatchDescription(
            name: "Milk", labelBasis: .serving(ServingSize(name: "1 cup")),
            nutrients: NutrientValues([.energy: 110])
        )
        let applied = try #require(LabelCorrection.applying(scanned, to: food))
        #expect(abs((applied.nutrients[.calcium] ?? 0) - 300) < 0.0001)
        // The new basis keeps the cup's volume, so millilitres still log.
        #expect(applied.basis == .serving(ServingSize(name: "1 cup", milliliters: 250)))
        #expect(applied.servingSizes.isEmpty)
        let factor = try ServingScaler.factor(for: .milliliters(100), basis: applied.basis, servings: applied.servingSizes)
        #expect(abs((applied.nutrients.scaled(by: factor)[.calcium] ?? 0) - 120) < 0.0001)
    }

    @Test func theLabelsServingReplacesTheFoodsServingOfTheSameName() throws {
        let food = FoodMatchDescription(
            name: "Cheerios", labelBasis: .per100Grams,
            servingSizes: [ServingSize(name: "1 cup", grams: 27)],
            nutrients: NutrientValues([.energy: 379, .sodium: 552])
        )
        let scanned = FoodMatchDescription(
            name: "Cheerios", labelBasis: .serving(ServingSize(name: "1 cup", grams: 30)),
            nutrients: NutrientValues([.energy: 114])
        )
        let applied = try #require(LabelCorrection.applying(scanned, to: food))
        // The label states the cup's weight now; the old one isn't kept.
        #expect(applied.basis == scanned.labelBasis)
        #expect(applied.servingSizes.isEmpty)
        #expect(abs((applied.nutrients[.sodium] ?? 0) - 165.6) < 0.0001)
    }

    @Test func aMatchingLabelThatMissedNutrientsOffersNothing() {
        let scanned = FoodMatchDescription(
            name: "Cheerios", labelBasis: .serving(ServingSize(name: "1 cup (27 g)", grams: 27)),
            nutrients: NutrientValues([.energy: 100, .totalSugars: 1])
        )
        let correction = LabelCorrection.compare(food: databaseCheerios, scanned: scanned)
        #expect(correction.isEmpty)
        #expect(!correction.canApply)
        #expect(Set(correction.unread.map(\.nutrient)) == [.totalFat, .sodium, .totalCarbohydrate, .protein])
    }

    @Test func unrelatedBasesAreIncomparable() {
        let scanned = FoodMatchDescription(
            name: "Cheerios", labelBasis: .serving(ServingSize(name: "1 cup")),
            nutrients: NutrientValues([.energy: 100])
        )
        let correction = LabelCorrection.compare(food: databaseCheerios, scanned: scanned)
        #expect(correction.isIncomparable)
        #expect(!correction.isEmpty)
        // The unread nutrients couldn't be kept, so Apply isn't offered.
        #expect(correction.applied == nil)
        #expect(!correction.canApply)
    }

    @Test func anIncomparableLabelThatReadEverythingCanStillBeApplied() throws {
        let food = FoodMatchDescription(
            name: "Cheerios", labelBasis: .per100Grams,
            nutrients: NutrientValues([.energy: 379, .totalSugars: 3.4])
        )
        let scanned = FoodMatchDescription(
            name: "Cheerios", labelBasis: .serving(ServingSize(name: "1 cup")),
            nutrients: NutrientValues([.energy: 100, .totalSugars: 1, .protein: 3])
        )
        let correction = LabelCorrection.compare(food: food, scanned: scanned)
        #expect(correction.isIncomparable)
        #expect(correction.canApply)
        #expect(correction.applied?.nutrients == scanned.nutrients)
    }

    // MARK: Stored results

    @Test func scanResultsRoundTrip() throws {
        let label = NormalizedLabel(
            name: "Pineapple Passion Mango Cocktail", brand: "Dole", netQuantity: "340 mL",
            basis: .serving(ServingSize(name: "1 can (340 mL)", milliliters: 340)),
            nutrients: NutrientValues([.energy: 150, .totalFat: 5]), uncertainFields: ["brand"]
        )
        let flags = [
            LabelFlag(field: .nutrient(.energy), reason: .energyMismatch(stated: 150, computed: 185)),
            LabelFlag(field: .nutrient(.totalSugars), reason: .exceedsParent(.totalCarbohydrate)),
            LabelFlag(field: .nutrients, reason: .unmappedRow("Vitamin K")),
            LabelFlag(field: .brand, reason: .modelUncertain),
            LabelFlag(field: .servingWeight, reason: .missingServingWeight),
        ]
        for result in [
            PendingScanResult.draft(LabelDraft(label: label, flags: flags)),
            .unavailable(message: "Apple Intelligence is off.", canOpenSettings: true),
            .failed(message: "The label couldn’t be read."),
        ] {
            #expect(PendingScanResult.decode(result.encoded()) == result)
        }
        #expect(PendingScanResult.decode(Data("{}".utf8)) == nil)
    }
}

@Suite("Product nutrition preview")
struct ProductNutritionPreviewTests {
    private func product(basis: LabelBasis, serving: ServingSize?, nutrients: [Nutrient: Double]) -> BarcodeProduct {
        BarcodeProduct(gtin: GTIN("068100084665")!, name: "Peanut Butter", labelBasis: basis, nutrients: NutrientValues(nutrients), serving: serving)
    }

    @Test("Scales to the serving when it has a weight, and leaves unknown values nil")
    func perServing() {
        let serving = ServingSize(name: "1 tbsp (15 g)", grams: 15)
        let preview = ProductNutritionPreview(product(basis: .per100Grams, serving: serving, nutrients: [.energy: 600, .protein: 20]))
        #expect(preview.basis == .serving(serving))
        #expect(preview.energy == 90)
        #expect(preview.protein == 3)
        #expect(preview.fat == nil)
        #expect(preview.carbohydrate == nil)
    }

    @Test("Falls back to 100 g or 100 ml with no usable serving")
    func per100() {
        let none = ProductNutritionPreview(product(basis: .per100Grams, serving: nil, nutrients: [.energy: 600, .totalFat: 46]))
        #expect(none.basis == .per100Grams)
        #expect(none.energy == 600)
        #expect(none.fat == 46)

        // A serving with no weight can't be scaled; a weight against a
        // per-100 ml product isn't convertible without a density.
        let unmeasured = ProductNutritionPreview(product(basis: .per100Grams, serving: ServingSize(name: "1 cup"), nutrients: [.energy: 100]))
        #expect(unmeasured.basis == .per100Grams)
        let mismatched = ProductNutritionPreview(product(basis: .per100Milliliters, serving: ServingSize(name: "1 can (355 g)", grams: 355), nutrients: [.energy: 40]))
        #expect(mismatched.basis == .per100Milliliters)
        #expect(mismatched.energy == 40)
    }
}
