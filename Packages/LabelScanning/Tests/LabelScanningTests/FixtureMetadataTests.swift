import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

/// The fixtures are committed to a public repository, so none may carry
/// GPS location metadata. See LabelScanningEvaluation/Fixtures/README.md.
struct FixtureMetadataTests {
    @Test func noFixtureHasGPSMetadata() throws {
        let images = Fixtures.images()
        #expect(!images.isEmpty, "No fixtures found in \(Fixtures.directory.path)")
        for url in images {
            let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil), "\(url.lastPathComponent) isn't readable")
            #expect(!Self.hasGPS(source), "\(url.path) has GPS metadata. Strip it before committing (see the fixtures README).")
        }
    }

    /// The check itself catches a GPS-tagged image.
    @Test func detectsGPSMetadata() throws {
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
        let context = try #require(CGContext(
            data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        let image = try #require(context.makeImage())
        let gps: [CFString: Any] = [kCGImagePropertyGPSLatitude: 45.4, kCGImagePropertyGPSLatitudeRef: "N"]
        CGImageDestinationAddImage(destination, image, [kCGImagePropertyGPSDictionary: gps] as CFDictionary)
        #expect(CGImageDestinationFinalize(destination))

        let source = try #require(CGImageSourceCreateWithData(data, nil))
        #expect(Self.hasGPS(source))
    }

    static func hasGPS(_ source: CGImageSource) -> Bool {
        (0..<CGImageSourceGetCount(source)).contains { index in
            let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
            return properties?[kCGImagePropertyGPSDictionary] != nil
        }
    }
}
