import Testing
@testable import HealthCore

/// Choosing the barcode a skipped scan keeps from its two photos.
struct ScanBarcodesTests {
    private let front = GTIN("036000291452")
    private let panel = GTIN("4006381333931", symbology: .ean13)

    @Test func theFrontsBarcodeWinsThenWhicheverExists() {
        #expect(ScanBarcodes.choose(front: front, panel: panel) == front)
        #expect(ScanBarcodes.choose(front: nil, panel: panel) == panel)
        #expect(ScanBarcodes.choose(front: front, panel: nil) == front)
        #expect(ScanBarcodes.choose(front: nil, panel: nil) == nil)
    }
}
