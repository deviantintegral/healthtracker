import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Loads and resizes photos with ImageIO and Core Graphics, so the package
/// needs no UI framework.
public enum LabelImage {
    /// Decodes an image file, applying its EXIF orientation. With
    /// `maxPixelSize`, the longest side is scaled down to at most that.
    public static func load(contentsOf url: URL, maxPixelSize: Int? = nil) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return image(from: source, maxPixelSize: maxPixelSize)
    }

    public static func load(data: Data, maxPixelSize: Int? = nil) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return image(from: source, maxPixelSize: maxPixelSize)
    }

    private static func image(from source: CGImageSource, maxPixelSize: Int?) -> CGImage? {
        var options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        if let maxPixelSize {
            options[kCGImageSourceThumbnailMaxPixelSize] = maxPixelSize
        } else if let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                  let width = properties[kCGImagePropertyPixelWidth] as? Int,
                  let height = properties[kCGImagePropertyPixelHeight] as? Int {
            options[kCGImageSourceThumbnailMaxPixelSize] = max(width, height)
        }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// The image scaled so its longest side is at most `longestSide` pixels.
    /// Smaller images are returned unchanged.
    public static func downscaled(_ image: CGImage, longestSide: Int) -> CGImage {
        let longest = max(image.width, image.height)
        guard longest > longestSide, longestSide > 0 else { return image }
        let scale = Double(longestSide) / Double(longest)
        let width = max(1, Int((Double(image.width) * scale).rounded()))
        let height = max(1, Int((Double(image.height) * scale).rounded()))
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return image }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage() ?? image
    }

    /// The longest side of a Food's stored photos (the front in
    /// `thumbnailData`, the panel in `panelPhotoData`, and a recipe's
    /// photo), in pixels: large enough to read a label's small print.
    public static let thumbnailLongestSide = 1024

    /// A JPEG of `image` scaled down to `longestSide`, for storing as a
    /// Food's photo. Quality 0.8 keeps JPEG artefacts from blurring small
    /// print. `nil` if encoding fails.
    public static func thumbnailJPEG(
        from image: CGImage,
        longestSide: Int = thumbnailLongestSide,
        quality: Double = 0.8
    ) -> Data? {
        let small = downscaled(image, longestSide: longestSide)
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data as CFMutableData,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else { return nil }
        let options: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
        CGImageDestinationAddImage(destination, small, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }
}
