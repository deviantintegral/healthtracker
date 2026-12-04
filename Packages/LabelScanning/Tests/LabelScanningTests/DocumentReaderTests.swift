import Foundation
import LabelScanning
import Testing

struct DocumentReaderTests {
    /// Real OCR on a committed panel photo. Runs on CI's macOS runner, which
    /// has Vision but no Apple Intelligence.
    @Test func readsANutritionPanel() async throws {
        let url = Fixtures.directory.appending(path: "dole-pineapple-passion-mango-cocktail/panel.jpg")
        let image = try #require(LabelImage.load(contentsOf: url))
        let page = try await DocumentReader().read(image)
        let text = page.transcript.lowercased()
        #expect(text.contains("calories"), "Transcript: \(page.transcript)")
        #expect(text.contains("sodium"))
    }

    @Test func downscalesToTheLongestSide() throws {
        let url = Fixtures.directory.appending(path: "wowbutter-creamy/front.jpg")
        let image = try #require(LabelImage.load(contentsOf: url))
        let small = LabelImage.downscaled(image, longestSide: 512)
        #expect(max(small.width, small.height) == 512)
        #expect(LabelImage.downscaled(small, longestSide: 1024).width == small.width)
    }
}
