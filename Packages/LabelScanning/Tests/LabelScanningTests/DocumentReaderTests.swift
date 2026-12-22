import CoreGraphics
import Foundation
import HealthCore
import LabelScanning
import Testing

struct DocumentReaderTests {
    /// Real OCR on a committed panel photo. On virtual Macs (GitHub's runners
    /// and the UTM guests in docs/mac-vm.md), Vision text recognition throws
    /// `unknownError` (likely no Neural Engine), so there the failure is a
    /// known issue; on a real Mac it must pass.
    @Test func readsANutritionPanel() async throws {
        let url = Fixtures.directory.appending(path: "dole-pineapple-passion-mango-cocktail/panel.jpg")
        let image = try #require(LabelImage.load(contentsOf: url))
        try await withKnownIssue("Vision text recognition fails on virtual Macs", isIntermittent: true) {
            let page = try await DocumentReader().read(image)
            let text = page.transcript.lowercased()
            #expect(text.contains("calories"), "Transcript: \(page.transcript)")
            #expect(text.contains("sodium"))
        } when: {
            ProcessInfo.processInfo.environment["CI"] != nil || isVirtualMac
        }
    }

    /// Whether this process runs in a virtual machine (`kern.hv_vmm_present`).
    private var isVirtualMac: Bool {
        var present: Int32 = 0
        var size = MemoryLayout<Int32>.size
        return sysctlbyname("kern.hv_vmm_present", &present, &size, nil, 0) == 0 && present == 1
    }

    @Test func downscalesToTheLongestSide() throws {
        let url = Fixtures.directory.appending(path: "wowbutter-creamy/front.jpg")
        let image = try #require(LabelImage.load(contentsOf: url))
        let small = LabelImage.downscaled(image, longestSide: 512)
        #expect(max(small.width, small.height) == 512)
        #expect(LabelImage.downscaled(small, longestSide: 1024).width == small.width)
    }

    /// A 3000 px photo is stored at 1024 px on its longest side, and a
    /// portrait one keeps its aspect ratio.
    @Test func storesALargePhotoAt1024Pixels() throws {
        let context = try #require(CGContext(
            data: nil, width: 2250, height: 3000, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(red: 0.9, green: 0.6, blue: 0.2, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 2250, height: 3000))
        let image = try #require(context.makeImage())
        let data = try #require(LabelImage.thumbnailJPEG(from: image))
        let stored = try #require(LabelImage.load(data: data))
        #expect(stored.height == 1024)
        #expect(stored.width == 768)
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
