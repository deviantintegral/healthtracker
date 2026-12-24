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

    @Test(arguments: ["Eggs, milk, bread.\n", ""])
    func anotherFileNamedAsAPDFIsIgnored(contents: String) throws {
        #expect(OpenedFile(url: try Self.file("list.pdf", contents)) == nil)
    }

    @Test func otherFilesAreIgnored() throws {
        #expect(OpenedFile(url: try Self.file("notes.txt", "%PDF-1.7\n")) == nil)
    }

    @Test func aDroppedPDFFileStartsTheImport() async throws {
        let image = try Self.file("photo.png", "not read")
        let pdf = try Self.file("menu.pdf", "%PDF-1.7\n")
        let providers = [NSItemProvider(object: image as NSURL), NSItemProvider(object: pdf as NSURL)]
        let request = await RestaurantImportSheetItems.pdfRequest(from: providers)
        guard case .file(let url) = request else {
            Issue.record("expected a file, got \(String(describing: request))")
            return
        }
        #expect(url.lastPathComponent == "menu.pdf")
    }

    @Test func aDroppedPDFWithoutAFileStartsTheImport() async {
        let data = Data("%PDF-1.7\n".utf8)
        let provider = Self.provider(data, .pdf)
        provider.suggestedName = "menu.pdf"
        let request = await RestaurantImportSheetItems.pdfRequest(from: [provider])
        #expect(request == .pdf(data, fileName: "menu.pdf"))
    }

    @Test func droppedPhotosAreLeftToScanFood() async throws {
        let image = try Self.file("photo.png", "not read")
        let data = Self.provider(Data([0x89]), .png)
        let request = await RestaurantImportSheetItems.pdfRequest(from: [NSItemProvider(object: image as NSURL), data])
        #expect(request == nil)
    }
}
