import HealthCore
import Testing

/// Barcodes typed or corrected by hand (Enter Barcode…, Edit Barcode…).
struct BarcodeEntryTests {
    @Test func aPrintedCodeReadsAsTheScannedOne() throws {
        let gtin = try #require(GTIN("068100084665"))
        #expect(BarcodeEntry("068100084665") == .barcode(gtin))
        // As printed, in groups, and with the text a paste brings along.
        #expect(BarcodeEntry("0 68100-08466 5\n") == .barcode(gtin))
        #expect(BarcodeEntry("0–68100–08466–5") == .barcode(gtin))
        // The same product as an EAN-13 and a GTIN-14.
        #expect(BarcodeEntry("0068100084665") == .barcode(gtin))
        #expect(BarcodeEntry("00068100084665") == .barcode(gtin))
    }

    @Test func theShownCodeOfAnyBarcodeReadsBack() throws {
        for code in ["068100084665", "4006381333931", "96385074", "10614141000415"] {
            let gtin = try #require(GTIN(code))
            #expect(BarcodeEntry(gtin.displayCode) == .barcode(gtin))
        }
    }

    @Test func eightDigitsAreAUPCEOrAnEAN8() throws {
        // 04252614 is the UPC-E of 042100005264, and not a valid EAN-8.
        let upcE = try #require(GTIN("042100005264"))
        #expect(GTIN("04252614") == nil)
        #expect(BarcodeEntry("04252614") == .barcode(upcE))
        let ean8 = try #require(GTIN("96385074", symbology: .ean8))
        #expect(BarcodeEntry("96385074") == .barcode(ean8))
    }

    @Test func aMistakeSaysWhatIsWrong() {
        #expect(BarcodeEntry("") == .notDigits)
        #expect(BarcodeEntry("  ") == .notDigits)
        #expect(BarcodeEntry("06810008466O") == .notDigits)
        #expect(BarcodeEntry("٠٦٨١٠٠٠٨٤٦٦٥") == .notDigits)
        // The small first digit was missed.
        #expect(BarcodeEntry("68100084665") == .wrongLength(11))
        #expect(BarcodeEntry("068100084666") == .wrongDigit)
        #expect(BarcodeEntry("068100804665") == .wrongDigit)
    }
}
