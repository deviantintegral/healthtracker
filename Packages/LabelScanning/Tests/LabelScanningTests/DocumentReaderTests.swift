import Foundation
import LabelScanning
import Testing

struct DocumentReaderTests {
    /// Real OCR on a committed panel photo. On GitHub's virtual Macs, Vision
    /// text recognition throws `unknownError` (likely no Neural Engine), so
    /// there the failure is a known issue; on a real Mac it must pass.
    @Test func readsANutritionPanel() async throws {
        let url = Fixtures.directory.appending(path: "dole-pineapple-passion-mango-cocktail/panel.jpg")
        let image = try #require(LabelImage.load(contentsOf: url))
        try await withKnownIssue("Vision text recognition fails on CI's virtual Macs", isIntermittent: true) {
            let page = try await DocumentReader().read(image)
            let text = page.transcript.lowercased()
            #expect(text.contains("calories"), "Transcript: \(page.transcript)")
            #expect(text.contains("sodium"))
        } when: {
            ProcessInfo.processInfo.environment["CI"] != nil
        }
    }

    @Test func downscalesToTheLongestSide() throws {
        let url = Fixtures.directory.appending(path: "wowbutter-creamy/front.jpg")
        let image = try #require(LabelImage.load(contentsOf: url))
        let small = LabelImage.downscaled(image, longestSide: 512)
        #expect(max(small.width, small.height) == 512)
        #expect(LabelImage.downscaled(small, longestSide: 1024).width == small.width)
    }

    @Test func makesASmallJPEGThumbnail() throws {
        let url = Fixtures.directory.appending(path: "wowbutter-creamy/front.jpg")
        let image = try #require(LabelImage.load(contentsOf: url))
        let data = try #require(LabelImage.thumbnailJPEG(from: image))
        let thumbnail = try #require(LabelImage.load(data: data))
        #expect(max(thumbnail.width, thumbnail.height) == LabelImage.thumbnailLongestSide)
        #expect(data.count < 200_000)
    }
}
