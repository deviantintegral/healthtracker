import Foundation
import HealthCore
import HealthCoreReferenceData
import Testing
@testable import ReferenceFoodSources

/// Checks the committed Barcodes-CA.bin, as the app loads it. Spot values
/// were read from the pinned Open Food Facts dump (2026-12-04) when the
/// file was generated.
@Suite("Bundled Canadian barcode file")
struct BundledBarcodeFileTests {
    let catalogue: BarcodeCatalogue

    init() throws {
        catalogue = try #require(BarcodeCatalogue.bundled.first { $0.region == "CA" })
    }

    @Test("Credits Open Food Facts, as pinned")
    func header() {
        #expect(catalogue.source == PinnedSources.openFoodFacts)
        #expect(catalogue.source.id == "openFoodFacts")
        #expect(catalogue.source.licenceName.contains("ODbL"))
        #expect(catalogue.source.endorsement.contains("ndorse"))
        #expect(catalogue.header.formatVersion == BarcodeCatalogue.blockedFormatVersion)
    }

    /// Every product with at least one unique scan in the pinned dump.
    static let count = 27_461

    @Test("Holds every scanned product, sorted by unique GTIN, none in-store")
    func integrity() throws {
        #expect(catalogue.count == Self.count)
        let products = try catalogue.allProducts()
        #expect(products.count == Self.count)
        #expect(zip(products, products.dropFirst()).allSatisfy { $0.gtin < $1.gtin })
        for product in products {
            #expect(!product.gtin.isRestrictedCirculation, "\(product.gtin)")
            #expect(!product.name.isEmpty, "\(product.gtin)")
            #expect((product.nutrients[.energy] ?? -1) >= 0, "\(product.gtin) has no energy")
        }
    }

    struct Spot: Sendable, CustomStringConvertible {
        var code: String
        var name: String
        var energy: Double
        var basis: LabelBasis
        var description: String { code }
    }

    @Test("Spot products match the dump", arguments: [
        Spot(code: "068100084665", name: "PEANUT BUTTER", energy: 600, basis: .per100Grams),
        Spot(code: "057000002992", name: "Tomato Ketchup", energy: 133.33333, basis: .per100Milliliters),
        Spot(code: "061148179010", name: "Lentil & Vegetable Soup", energy: 150, basis: .per100Milliliters),
        Spot(code: "675625323188", name: "Flocons D'Avoine", energy: 375, basis: .per100Grams),
        Spot(code: "064200116473", name: "Ready Cut Macaroni", energy: 352.94116, basis: .per100Grams),
    ])
    func spotProducts(spot: Spot) throws {
        let gtin = try #require(GTIN(spot.code))
        let product = try #require(catalogue.product(for: gtin))
        #expect(product.name == spot.name)
        #expect(product.nutrients[.energy] == spot.energy)
        #expect(product.labelBasis == spot.basis)
    }
}

/// Checks the committed Barcodes-US.bin, as the app loads it. Spot values
/// were read from the pinned FDC Branded Foods download (October 2026)
/// when the file was generated.
@Suite("Bundled US barcode file")
struct BundledUSBarcodeFileTests {
    let catalogue: BarcodeCatalogue

    init() throws {
        catalogue = try #require(BarcodeCatalogue.bundled.first { $0.region == "US" })
    }

    @Test("Credits FDC Branded Foods, as pinned")
    func header() {
        #expect(catalogue.source == PinnedSources.fdcBranded)
        #expect(catalogue.source.licenceName.contains("CC0"))
        #expect(catalogue.header.formatVersion == BarcodeCatalogue.blockedFormatVersion)
        #expect(catalogue.count == 423_079)
    }

    @Test("Blocks are in GTIN order, and sampled blocks hold valid products")
    func integrity() throws {
        let firsts = catalogue.blockFirstGTINs
        #expect(firsts.count == catalogue.header.blocks)
        #expect(zip(firsts, firsts.dropFirst()).allSatisfy { $0 < $1 })
        // The first product of every 50th block.
        for first in stride(from: 0, to: firsts.count, by: 50).map({ firsts[$0] }) {
            let gtin = try #require(GTIN(first))
            let product = try #require(catalogue.product(for: gtin), "\(first) is indexed but not found")
            #expect(!product.name.isEmpty)
            #expect(!product.gtin.isRestrictedCirculation)
            #expect((product.nutrients[.energy] ?? -1) >= 0, "\(first) has no energy")
        }
    }

    @Test("Spot products match the download", arguments: [
        BundledBarcodeFileTests.Spot(code: "016000163621", name: "Fruity Cheerios Cereal", energy: 389, basis: .per100Grams),
        BundledBarcodeFileTests.Spot(code: "070404004942", name: "WHITE COOKING WINE", energy: 83, basis: .per100Milliliters),
        BundledBarcodeFileTests.Spot(code: "654954220467", name: "CANDY CANES", energy: 423, basis: .per100Grams),
        BundledBarcodeFileTests.Spot(code: "030223024279", name: "SMOKEMASTER BLACK FOREST HAM SANDWICH, SMOKEMASTER BLACK FOREST HAM", energy: 205, basis: .per100Grams),
        BundledBarcodeFileTests.Spot(code: "857832002814", name: "PEANUT CARAMEL JUMBO, PEANUT CARAMEL", energy: 480, basis: .per100Grams),
    ])
    func spotProducts(spot: BundledBarcodeFileTests.Spot) throws {
        let gtin = try #require(GTIN(spot.code))
        let product = try #require(catalogue.product(for: gtin))
        #expect(product.name == spot.name)
        #expect(product.nutrients[.energy] == spot.energy)
        #expect(product.labelBasis == spot.basis)
    }

    @Test("A code in both bundled files resolves to the region's own")
    func regionOrder() throws {
        let bundled = BarcodeCatalogue.bundled
        let cheerios = try #require(GTIN("016000163621"))
        #expect(BarcodeCatalogue.product(for: cheerios, region: "US", in: bundled)?.catalogue.source.id == "fdcBranded")
        #expect(BarcodeCatalogue.product(for: cheerios, region: "CA", in: bundled)?.catalogue.source.id == "openFoodFacts")
        #expect(BarcodeCatalogue.product(for: cheerios, region: "GB", in: bundled)?.catalogue.source.id == "openFoodFacts")
        let wine = try #require(GTIN("070404004942"))
        #expect(BarcodeCatalogue.product(for: wine, region: "CA", in: bundled)?.catalogue.source.id == "fdcBranded")
    }
}
