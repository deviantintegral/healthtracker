import Foundation
import Testing
import UniformTypeIdentifiers
@testable import HealthTracker

/// Which files opened from outside, or dropped on Foods, start a restaurant
/// menu import.
@MainActor
struct OpenedFileTests {
    private static func file(_ name: String, _ contents: String) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: name)
        try Data(contents.utf8).write(to: url)
        return url
    }

    /// Data with no file behind it, as dragged out of another app.
    private static func provider(_ data: Data, _ type: UTType) -> NSItemProvider {
        let provider = NSItemProvider()
        provider.registerDataRepresentation(for: type) { completion in
            completion(data, nil)
            return nil
        }
        return provider
    }

    @Test(arguments: ["Nutrition.pdf", "NUTRITION.PDF"])
    func aPDFIsRecognised(name: String) throws {
        let url = try Self.file(name, "%PDF-1.7\n")
        #expect(OpenedFile(url: url) == .nutritionPDF(url))
    }

    /// So the import sheet can say why it can't be opened.
    @Test func aPDFThatCannotBeReadGoesByItsName() {
        let url = URL(filePath: "/nowhere/menu.pdf")
        #expect(OpenedFile(url: url) == .nutritionPDF(url))
    }

    /// Whatever it holds: the import sheet reads it, or says it isn't a PDF.
    @Test(arguments: ["\u{FEFF}%PDF-1.7\n", "<html>Not found</html>", ""])
    func anyFileNamedAsAPDFStartsTheImport(contents: String) throws {
        let url = try Self.file("menu.pdf", contents)
        #expect(OpenedFile(url: url) == .nutritionPDF(url))
    }

    @Test func otherFilesAreIgnored() throws {
        #expect(OpenedFile(url: try Self.file("notes.txt", "%PDF-1.7\n")) == nil)
    }

    /// Nothing dropped is lost: each PDF is a menu, and the rest are photos.
    @Test func everyDroppedPDFStartsAnImport() async throws {
        let image = NSItemProvider(object: try Self.file("photo.png", "not read") as NSURL)
        let dinner = NSItemProvider(object: try Self.file("dinner.pdf", "%PDF-1.7\n") as NSURL)
        let drinks = NSItemProvider(object: try Self.file("drinks.pdf", "%PDF-1.7\n") as NSURL)
        let sorted = await RestaurantImportSheetItems.sorted([dinner, image, drinks])
        let names = sorted.menus.map { request in
            if case .file(let url) = request { url.lastPathComponent } else { "not a file" }
        }
        #expect(names == ["dinner.pdf", "drinks.pdf"])
        #expect(sorted.photos == [image])
    }

    @Test func aDroppedPDFWithoutAFileStartsTheImport() async {
        let data = Data("%PDF-1.7\n".utf8)
        let provider = Self.provider(data, .pdf)
        provider.suggestedName = "menu.pdf"
        let sorted = await RestaurantImportSheetItems.sorted([provider])
        #expect(sorted.menus == [.pdf(data, fileName: "menu.pdf")])
        #expect(sorted.photos.isEmpty)
    }

    @Test func otherDroppedFilesAreLeftToScanFood() async throws {
        let providers = [
            NSItemProvider(object: try Self.file("photo.png", "not read") as NSURL),
            Self.provider(Data([0x89]), .png),
            NSItemProvider(object: try Self.file("list.pdf", "Eggs, milk, bread.\n") as NSURL),
        ]
        let sorted = await RestaurantImportSheetItems.sorted(providers)
        #expect(sorted.menus.isEmpty)
        #expect(sorted.photos == providers)
    }
}
