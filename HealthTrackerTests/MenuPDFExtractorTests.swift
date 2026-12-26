import CoreGraphics
import Foundation
import HealthCore
import PDFKit
import Testing
@testable import HealthTracker

/// The invented restaurant menus of HealthCore's tests, in this bundle as the
/// `RestaurantMenus` folder.
enum MenuFixtures {
    private final class Token {}

    static func data(_ folder: String, _ name: String, _ fileExtension: String) throws -> Data {
        let resources = try #require(Bundle(for: Token.self).resourceURL)
        return try Data(contentsOf: resources.appending(path: "RestaurantMenus/\(folder)/\(name).\(fileExtension)"))
    }

    static func pdf(_ name: String) throws -> Data { try data("pdfs", name, "pdf") }

    static func expectedItems(_ name: String) throws -> [RestaurantMenuItem] {
        try JSONDecoder().decode([RestaurantMenuItem].self, from: data("expected", name, "json"))
    }
}

struct MenuPDFExtractorTests {
    @Test(arguments: ["standard-en", "reordered-fr", "no-serving-allergens", "rotated-headers", "sizes-under-dishes"])
    func readsTheFixtureMenu(name: String) throws {
        let document = try MenuPDFExtractor.document(from: MenuFixtures.pdf(name), fileName: "\(name).pdf")
        let items = try MenuImportReader.read(document).items
        let expected = try MenuFixtures.expectedItems(name)

        #expect(document.kind == .pdf)
        #expect(document.hints.fileName == "\(name).pdf")
        #expect(document.hints.documentTitle?.contains("Juniper Lane") == true)
        #expect(items.count == expected.count)
        for (item, wanted) in zip(items, expected) {
            #expect(item == wanted)
        }
    }

    /// A page shown turned (/Rotate) gives boxes as it is shown: top-left
    /// origin, with level text wider than tall.
    @Test func boxesFollowTheShownPageOfARotatedPage() throws {
        // Read upwards on a 612 x 792 page whose corner isn’t at zero, so
        // level once turned clockwise.
        let data = rawPDF(
            pageEntries: "/MediaBox [100 200 712 992] /Rotate 90",
            content: "BT /F1 12 Tf 0 1 -1 0 200 250 Tm (Smoked Paprika Chicken Skewers) Tj ET")

        let runs = try MenuPDFExtractor.document(from: data, fileName: nil).runs

        #expect(runs.map(\.text) == ["Smoked", "Paprika", "Chicken", "Skewers"])
        let first = try #require(runs.first)
        #expect(abs(first.x - 50) < 2)
        // The baseline is 100 points below the shown page's top.
        #expect(first.y > 85 && first.y < 100)
        #expect(first.y + first.height > 99 && first.y + first.height < 106)
        #expect(first.width > first.height)
        #expect(runs.map(\.x) == runs.map(\.x).sorted())
    }

    /// A page can hold text past its edge, left from cutting up a larger one.
    @Test func leavesOutTextOutsideThePage() throws {
        let data = rawPDF(
            pageEntries: "/MediaBox [0 0 612 792] /CropBox [0 0 612 700]",
            content: "BT /F1 12 Tf 72 720 Td (Stray) Tj 0 -120 Td (Smoked Paprika Chicken Skewers) Tj 0 -640 Td (Below) Tj ET")
        let runs = try MenuPDFExtractor.document(from: data, fileName: nil).runs
        #expect(runs.map(\.text) == ["Smoked", "Paprika", "Chicken", "Skewers"])
    }

    @Test func refusesWhatIsNotAPDF() {
        var generator = SystemRandomNumberGenerator()
        let noise = Data((0..<4096).map { _ in UInt8.random(in: 0...255, using: &generator) })
        #expect(throws: MenuPDFError.notAPDF) { try MenuPDFExtractor.document(from: noise, fileName: nil) }
    }

    @Test func refusesALockedPDF() throws {
        let open = try #require(PDFDocument(data: MenuFixtures.pdf("standard-en")))
        let locked = try #require(open.dataRepresentation(options: [
            PDFDocumentWriteOption.userPasswordOption: "secret",
            PDFDocumentWriteOption.ownerPasswordOption: "owner",
        ]))
        #expect(throws: MenuPDFError.locked) { try MenuPDFExtractor.document(from: locked, fileName: nil) }
    }

    @Test func refusesAScan() throws {
        let scan = try drawnPDF(pages: 1) { context in
            context.fill(CGRect(x: 72, y: 72, width: 400, height: 600))
        }
        #expect(throws: MenuPDFError.noText) { try MenuPDFExtractor.document(from: scan, fileName: nil) }
    }

    @Test func refusesAnOversizedPDF() throws {
        let long = try drawnPDF(pages: MenuPDFExtractor.maximumPages + 1) { _ in }
        #expect(throws: MenuPDFError.tooLarge) { try MenuPDFExtractor.document(from: long, fileName: nil) }
        let heavy = Data(count: MenuPDFExtractor.maximumBytes + 1)
        #expect(throws: MenuPDFError.tooLarge) { try MenuPDFExtractor.document(from: heavy, fileName: nil) }
    }

    private func drawnPDF(pages: Int, draw: (CGContext) -> Void) throws -> Data {
        let data = NSMutableData()
        let consumer = try #require(CGDataConsumer(data: data))
        var box = CGRect(x: 0, y: 0, width: 612, height: 792)
        let context = try #require(CGContext(consumer: consumer, mediaBox: &box, nil))
        for _ in 0..<pages {
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
        }
        context.closePDF()
        return data as Data
    }

    /// A one-page PDF of Helvetica text, for what CoreGraphics can't draw.
    private func rawPDF(pageEntries: String, content: String) -> Data {
        let objects = [
            "<< /Type /Catalog /Pages 2 0 R >>",
            "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
            "<< /Type /Page /Parent 2 0 R \(pageEntries) /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>",
            "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>",
            "<< /Length \(content.utf8.count) >>\nstream\n\(content)\nendstream",
        ]
        var text = "%PDF-1.4\n"
        var offsets: [Int] = []
        for (index, body) in objects.enumerated() {
            offsets.append(text.utf8.count)
            text += "\(index + 1) 0 obj\n\(body)\nendobj\n"
        }
        let table = text.utf8.count
        text += "xref\n0 \(objects.count + 1)\n0000000000 65535 f \n"
        for offset in offsets {
            let digits = String(offset)
            text += String(repeating: "0", count: 10 - digits.count) + digits + " 00000 n \n"
        }
        text += "trailer\n<< /Size \(objects.count + 1) /Root 1 0 R >>\nstartxref\n\(table)\n%%EOF\n"
        return Data(text.utf8)
    }
}
