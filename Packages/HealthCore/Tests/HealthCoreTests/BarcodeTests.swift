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

    private func file(region: String, products: [BarcodeProduct]) throws -> Data {
        let source = BarcodeSourceInfo(
            id: "test", name: "Test", publisher: "Tests", version: "1", homepage: "https://example.com",
            licenceName: "Test", licenceURL: "https://example.com", attribution: "Test", endorsement: "None", files: []
        )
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
        #expect(catalogue.allProducts().map(\.name) == ["C", "A", "E", "D", "B"])
    }

    @Test func aLookupPrefersTheRegionsOwnFile() throws {
        let code = "036000291452"
        let canada = try BarcodeCatalogue(data: file(region: "CA", products: [product(code, name: "Canadian")]))
        let usa = try BarcodeCatalogue(data: file(region: "US", products: [product(code, name: "American"), product("4006381333931", name: "Only US")]))
        let gtin = GTIN(code)!
        #expect(BarcodeCatalogue.product(for: gtin, region: "US", in: [canada, usa])?.product.name == "American")
        #expect(BarcodeCatalogue.product(for: gtin, region: "ca", in: [usa, canada])?.product.name == "Canadian")
        #expect(BarcodeCatalogue.product(for: gtin, region: "FR", in: [canada, usa])?.product.name == "Canadian")
        #expect(BarcodeCatalogue.product(for: GTIN("4006381333931")!, region: "CA", in: [canada, usa])?.catalogue.region == "US")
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
        #expect(correction.nutrients.map(\.nutrient) == [.sodium, .dietaryFiber, .totalSugars])
        let sugars = correction.nutrients.first { $0.nutrient == .totalSugars }
        #expect(sugars?.current == 3.4)
        #expect(abs((sugars?.scanned ?? 0) - 10) < 0.001)
        #expect(correction.nutrients.first { $0.nutrient == .sodium }?.scanned == nil)
        #expect(correction.newServings == [ServingSize(name: "1 cup (30 g)", grams: 30)])
    }

    @Test func unrelatedBasesAreIncomparable() {
        let scanned = FoodMatchDescription(
            name: "Cheerios", labelBasis: .serving(ServingSize(name: "1 cup")),
            nutrients: NutrientValues([.energy: 100])
        )
        let correction = LabelCorrection.compare(food: databaseCheerios, scanned: scanned)
        #expect(correction.isIncomparable)
        #expect(!correction.isEmpty)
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
            .failed(message: "The label couldn't be read."),
        ] {
            #expect(PendingScanResult.decode(result.encoded()) == result)
        }
        #expect(PendingScanResult.decode(Data("{}".utf8)) == nil)
    }
}
