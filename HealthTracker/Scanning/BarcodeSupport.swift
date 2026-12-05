import CoreGraphics
import Foundation
import HealthCore
import HealthStore
import LabelScanning
import SwiftUI
import Vision

/// This installation's identifier for pending scans: the device that took a
/// scan's photos runs it. Kept in device-local defaults, never synced.
enum ScanDevice {
    private static let key = "scanDeviceID"

    static var id: String {
        if let id = UserDefaults.standard.string(forKey: key) { return id }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: key)
        return id
    }
}

/// The user's region, for searching their own country's barcode file first
/// (the order is HealthCore's `BarcodeCatalogue.searchOrder`).
enum BarcodeRegion {
    /// `-barcode-region US`: UI tests pin the region, since a simulator's
    /// follows the host. Honoured only with `AppStore.uiTestingArgument`.
    static let argument = "-barcode-region"

    static var current: String? {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains(AppStore.uiTestingArgument), let index = arguments.firstIndex(of: argument), arguments.indices.contains(index + 1) {
            return arguments[index + 1]
        }
        return Locale.current.region?.identifier
    }
}

/// Reads product barcodes from still photos with Vision: on the Mac from
/// an opened, dropped, pasted or Continuity Camera photo, and on iOS from
/// a photo chosen from the library.
enum BarcodeReader {
    /// The first retail barcode (UPC or EAN) in `image` with a valid check
    /// digit, or `nil`.
    @MainActor
    static func gtin(in image: CGImage) async -> GTIN? {
        if LabelScanService.isStubbed { return nil }
        var request = DetectBarcodesRequest()
        request.symbologies = [.ean13, .ean8, .upce]
        guard let observations = try? await request.perform(on: image) else { return nil }
        for observation in observations {
            guard let payload = observation.payloadString else { continue }
            if let gtin = GTIN(payload, symbology: symbology(observation.symbology)) {
                return gtin
            }
        }
        return nil
    }

    static func symbology(_ symbology: BarcodeSymbology) -> GTIN.Symbology {
        switch symbology {
        case .ean13: .ean13
        case .ean8: .ean8
        case .upce: .upcE
        default: .unknown
        }
    }

    /// The same for VisionKit's live scanner, which reports Vision's older
    /// symbology type.
    static func symbology(_ symbology: VNBarcodeSymbology) -> GTIN.Symbology {
        if symbology == .ean13 { return .ean13 }
        if symbology == .ean8 { return .ean8 }
        if symbology == .upce { return .upcE }
        return .unknown
    }
}

/// The JPEGs a pending scan keeps, scaled down as the model's input is.
enum ScanPhotoData {
    /// Large enough for the panel's small print, small enough to sync.
    static let longestSide = 2048

    static func jpeg(_ image: CGImage?) -> Data? {
        image.flatMap { LabelImage.thumbnailJPEG(from: $0, longestSide: longestSide, quality: 0.8) }
    }

    static func photos(of scan: PendingScan) -> ScanPhotos {
        ScanPhotos(
            front: scan.frontPhotoData.flatMap { LabelImage.load(data: $0) },
            panel: scan.panelPhotoData.flatMap { LabelImage.load(data: $0) }
        )
    }
}

/// The Food form's read-only Barcode row, with where the food's values came
/// from when the bundled barcode data has the product.
struct BarcodeSourceSection: View {
    let barcode: GTIN
    /// The food's name when the form opened: when both bundled files have
    /// the barcode, the source is the one whose product has this name.
    let name: String

    @State private var source: BarcodeSourceInfo?

    var body: some View {
        Section {
            LabeledContent("Barcode") {
                Text(verbatim: barcode.displayCode)
                    .monospacedDigit()
                    .textSelection(.enabled)
            }
            .accessibilityIdentifier("food-barcode")
            if let source {
                LabeledContent("Source") {
                    Text(verbatim: "\(source.name) (\(source.licenceName))")
                        .multilineTextAlignment(.trailing)
                }
                .accessibilityIdentifier("food-barcode-source")
            }
        } footer: {
            if source != nil {
                Text("Scanning this barcode finds this food. Its values came from a product database and may be checked against the label.")
            } else {
                Text("Scanning this barcode finds this food.")
            }
        }
        .task(id: barcode) {
            source = BarcodeFoodStore.bundledProduct(for: barcode, named: name, region: BarcodeRegion.current)?.source
        }
    }
}
