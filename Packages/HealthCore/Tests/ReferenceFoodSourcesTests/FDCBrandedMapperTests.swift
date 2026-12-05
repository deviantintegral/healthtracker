import Foundation
import HealthCore
import Testing
@testable import ReferenceFoodSources

/// The FDC Branded Foods rules on a committed excerpt of the CSV download:
/// real rows (Fruity Cheerios, Pompeian cooking wine) and made-up ones,
/// each testing one rule.
@Suite("FDC Branded Foods mapper")
struct FDCBrandedMapperTests {
    static func products(chunkSize: Int = 1 << 20) throws -> (products: [BarcodeProduct], counts: FDCBrandedMapper.Counts) {
        let directory = Bundle.module.url(forResource: "Fixtures", withExtension: nil)!.appendingPathComponent("fdcbranded")
        return try FDCBrandedMapper.products { name in
            CSVStream.chunks(of: try Data(contentsOf: directory.appendingPathComponent(name)), size: chunkSize)
        }
    }

    @Test("Keeps one row per valid GTIN, the latest, and skips rows without a name or energy")
    func selection() throws {
        let (products, counts) = try Self.products()
        // Left out: a bad check digit, an in-store code and a non-numeric
        // code (no GTIN), no energy, a blank name.
        #expect(products.map(\.gtin.digits) == [
            "00016000163621", "00036000291452", "00070404004942", "00073000000011",
            "00085000000038", "00085000000045", "00085000000052",
        ])
        #expect(counts == FDCBrandedMapper.Counts(rows: 15, rowsWithGTIN: 12, gtins: 9, withoutName: 1, withoutEnergy: 1, products: 7))

        let byGTIN = Dictionary(uniqueKeysWithValues: products.map { ($0.gtin.digits, $0) })
        // The latest available_date wins; on a tie, the higher fdc_id.
        #expect(byGTIN["00016000163621"]?.serving?.name == "1 cup (36 g)")
        #expect(byGTIN["00070404004942"]?.package?.name == "16 fl oz/1 PT/473 mL")
        #expect(byGTIN["00073000000011"]?.name == "OAT BAR")
        #expect(byGTIN["00073000000011"]?.brand == "Tie Bar")
    }

    @Test("Maps names, brands, basis, servings and nutrients as published")
    func mapping() throws {
        let byGTIN = Dictionary(uniqueKeysWithValues: try Self.products().products.map { ($0.gtin.digits, $0) })

        // Per 100 g with the household serving; unmapped nutrients (soluble
        // fibre) are left out. The package has no metric amount.
        #expect(byGTIN["00016000163621"] == BarcodeProduct(
            gtin: try #require(GTIN("016000163621")),
            name: "Fruity Cheerios Cereal",
            brand: "Cheerios",
            labelBasis: .per100Grams,
            nutrients: NutrientValues([
                .energy: 389, .protein: 8.33, .totalFat: 5.56, .totalCarbohydrate: 80.56, .totalSugars: 33.33,
                .sodium: 417, .vitaminA: 250,
            ]),
            serving: ServingSize(name: "1 cup (36 g)", grams: 36)
        ))

        // Per 100 ml (serving in ml), with the package's millilitres.
        let wine = try #require(byGTIN["00070404004942"])
        #expect(wine.labelBasis == .per100Milliliters)
        #expect(wine.serving == ServingSize(name: "2 Tbsp (30 ml)", milliliters: 30))
        #expect(wine.package == ServingSize(name: "16 fl oz/1 PT/473 mL", milliliters: 473))
        #expect(wine.nutrients[.sodium] == 633)

        // Hyphens are ignored; the owner stands in for a missing brand; a
        // quoted name keeps its comma and quotes; GS1 codes are written out.
        let chips = try #require(byGTIN["00036000291452"])
        #expect(chips.name == #"POTATO CHIPS, "KETTLE" STYLE"#)
        #expect(chips.brand == "Hyphen Snacks LLC")
        #expect(chips.serving == ServingSize(name: "1 oz (28 g)", grams: 28))

        // A serving in mg has no usable serving; vitamin A in IU isn't
        // converted.
        let vitamins = try #require(byGTIN["00085000000038"])
        #expect(vitamins.labelBasis == .per100Grams)
        #expect(vitamins.serving == nil)
        #expect(vitamins.nutrients[.vitaminA] == nil)

        // MLT is ml; "Amount per serving" isn't a measure.
        let soda = try #require(byGTIN["00085000000045"])
        #expect(soda.labelBasis == .per100Milliliters)
        #expect(soda.serving == ServingSize(name: "240 ml", milliliters: 240))
        #expect(soda.package == ServingSize(name: "12 fl oz/355 mL", milliliters: 355))

        // Single-precision noise in the serving is rounded off.
        let candy = try #require(byGTIN["00085000000052"])
        #expect(candy.serving == ServingSize(name: "1 CANDY CANE (14.2 g)", grams: 14.2))
        #expect(candy.package == ServingSize(name: "6 oz/170 g", grams: 170))
    }

    @Test("Records split across chunks read the same")
    func chunking() throws {
        #expect(try Self.products(chunkSize: 7).products == Self.products().products)
    }

    @Test("Barcodes normalise to GTINs")
    func barcodes() {
        #expect(FDCBrandedMapper.gtin(from: "00016000163621")?.digits == "00016000163621")
        // Leading zeros don't matter: FDC drops them in some rows.
        #expect(FDCBrandedMapper.gtin(from: "16000163621")?.digits == "00016000163621")
        #expect(FDCBrandedMapper.gtin(from: "016 000 163621")?.digits == "00016000163621")
        #expect(FDCBrandedMapper.gtin(from: "00016000163622") == nil, "bad check digit")
        #expect(FDCBrandedMapper.gtin(from: "2012345678903") == nil, "in-store code")
        #expect(FDCBrandedMapper.gtin(from: "84279810254X") == nil)
        #expect(FDCBrandedMapper.gtin(from: "00000016000163621")?.digits == "00016000163621", "extra leading zeros")
        #expect(FDCBrandedMapper.gtin(from: "100016000163621") == nil, "15 significant digits")
    }

    @Test("CSV streaming handles quotes, line breaks in fields and a byte-order mark")
    func csv() throws {
        let text = "\u{FEFF}a,b,c\r\n1,\"x, \"\"y\"\"\nz\",3\n\n4,,\"\"\n5"
        var rows: [[String]] = []
        for size in [1, 2, 100] {
            rows = []
            try CSVStream.read(CSVStream.chunks(of: Data(text.utf8), size: size), columns: ["c", "a", "b"]) { record, columns in
                rows.append(columns.map { record[$0] })
            }
            #expect(rows == [["3", "1", "x, \"y\"\nz"], ["", "4", ""], ["", "5", ""]], "chunk size \(size)")
        }
        #expect(throws: SourceError.self) {
            try CSVStream.read(CSVStream.chunks(of: Data(text.utf8)), columns: ["missing"]) { _, _ in }
        }
    }
}
