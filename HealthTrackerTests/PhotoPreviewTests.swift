import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import HealthTracker

struct PhotoPreviewTests {
    private let folder = FileManager.default.temporaryDirectory
        .appendingPathComponent("PhotoPreviewTests-\(UUID().uuidString)", isDirectory: true)

    private func jpeg(_ byte: UInt8) -> Data { Data([0xFF, 0xD8, byte, 0xFF, 0xD9]) }

    private func names(_ written: PhotoPreviewFiles.Written) -> [String] {
        written.urls.map(\.lastPathComponent)
    }

    @Test func writesTitledFilesAndEmptiesTheFolderBeforeTheNextPreview() throws {
        defer { PhotoPreviewFiles.clear(folder) }
        let request = try #require(PhotoPreviewRequest.food(name: "Oats / bran", front: jpeg(1), panel: jpeg(2)))
        let written = try PhotoPreviewFiles.write(request.photos, initialIndex: 1, in: folder)
        #expect(names(written) == ["Oats bran – Front.jpg", "Oats bran – Nutrition Panel.jpg"])
        #expect(written.first.lastPathComponent == "Oats bran – Nutrition Panel.jpg")
        #expect(try Data(contentsOf: written.urls[0]) == jpeg(1))

        let single = try #require(PhotoPreviewRequest.food(name: "  ", front: nil, panel: jpeg(3)))
        let next = try PhotoPreviewFiles.write(single.photos, in: folder)
        #expect(names(next) == ["Photo.jpg"])
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["Photo.jpg"])

        PhotoPreviewFiles.clear(folder)
        #expect(!FileManager.default.fileExists(atPath: folder.path))
    }

    @Test func requestsAreNilWithoutAPhotoAndScansAreTitledFrontAndPanel() throws {
        #expect(PhotoPreviewRequest.food(name: "Oats", front: nil, panel: Data()) == nil)
        #expect(PhotoPreviewRequest.scan(front: nil as Data?, panel: nil as Data?) == nil)
        let scan = try #require(PhotoPreviewRequest.scan(front: jpeg(1), panel: jpeg(2), initial: .panel))
        #expect(scan.photos.map(\.title) == ["Front", "Nutrition Panel"])
        #expect(scan.initialIndex == 1)
    }

    @Test func anInMemoryImageIsEncodedAtItsOwnSize() throws {
        defer { PhotoPreviewFiles.clear(folder) }
        let context = try #require(CGContext(
            data: nil, width: 3000, height: 1000, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let image = try #require(context.makeImage())
        let request = try #require(PhotoPreviewRequest.scan(front: nil, panel: image))
        #expect(request.photos.map(\.title) == ["Nutrition Panel"])
        let written = try PhotoPreviewFiles.write(request.photos, in: folder)
        let source = try #require(CGImageSourceCreateWithURL(written.first as CFURL, nil))
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        #expect(properties[kCGImagePropertyPixelWidth] as? Int == 3000)
    }
}
