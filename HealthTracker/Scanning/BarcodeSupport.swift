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

/// Reads product barcodes with Vision: from still photos (on the Mac an
/// opened, dropped, pasted or Continuity Camera photo, on iOS a photo
/// chosen from the library) and from the Mac camera's live frames. Both
/// accept exactly the same codes, through `gtin(payload:symbology:)`.
enum BarcodeReader {
    /// The barcodes a reader looks for: retail EAN and UPC codes (UPC-A
    /// reads as EAN-13).
    static let symbologies: [BarcodeSymbology] = [.ean13, .ean8, .upce]

    /// `symbologies` as Vision's older type, for `VNDetectBarcodesRequest`.
    static var visionSymbologies: [VNBarcodeSymbology] { [.ean13, .ean8, .upce] }

    /// The first retail barcode (UPC or EAN) in `image` with a valid check
    /// digit, or `nil`. The stubbed scanner finds none, unless a UI test
    /// passes `-stub-photo-barcode` (`LabelScanService.stubPhotoBarcode`).
    @MainActor
    static func gtin(in image: CGImage) async -> GTIN? {
        if LabelScanService.isStubbed { return LabelScanService.stubPhotoBarcode }
        var request = DetectBarcodesRequest()
        request.symbologies = symbologies
        guard let observations = try? await request.perform(on: image) else { return nil }
        return gtin(in: observations)
    }

    /// The barcode a scan's front and panel photos show, for a scan with
    /// none (No Barcode): each photo is read, and HealthCore's
    /// `ScanBarcodes.choose` picks (the front's wins). On-device only; the
    /// barcode is never looked up over the network.
    @MainActor
    static func gtin(in photos: ScanPhotos) async -> GTIN? {
        let front: GTIN? = if let image = photos.front { await gtin(in: image) } else { nil }
        let panel: GTIN? = if let image = photos.panel { await gtin(in: image) } else { nil }
        return ScanBarcodes.choose(front: front, panel: panel)
    }

    /// The first observation that makes a valid GTIN (check digit
    /// included), or `nil`.
    static func gtin(in observations: [BarcodeObservation]) -> GTIN? {
        observations.lazy.compactMap { gtin(payload: $0.payloadString, symbology: symbology($0.symbology)) }.first
    }

    /// The same for Vision's older observations, which the Mac camera's
    /// live reader gets.
    static func gtin(in observations: [VNBarcodeObservation]) -> GTIN? {
        observations.lazy.compactMap { gtin(payload: $0.payloadStringValue, symbology: symbology($0.symbology)) }.first
    }

    /// The one rule every reader uses: a payload is a barcode when it makes
    /// a valid GTIN for its symbology.
    static func gtin(payload: String?, symbology: GTIN.Symbology) -> GTIN? {
        payload.flatMap { GTIN($0, symbology: symbology) }
    }

    static func symbology(_ symbology: BarcodeSymbology) -> GTIN.Symbology {
        switch symbology {
        case .ean13: .ean13
        case .ean8: .ean8
        case .upce: .upcE
        default: .unknown
        }
    }

    /// The same for VisionKit's live scanner and `VNDetectBarcodesRequest`,
    /// which report Vision's older symbology type.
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

/// The Food form's read-only Barcode row, with the bundled barcode data that
/// lists the barcode and its licence. Nothing stored says whether the food's
/// values came from there or were typed in, so the text never claims either.
struct BarcodeSourceSection: View {
    let barcode: GTIN
    /// The food's name when the form opened: when both bundled files have
    /// the barcode, the one shown is the one whose product has this name.
    let name: String
    /// The form's values come from a label scan, not from the bundled
    /// product, even when the bundled data has this barcode.
    var valuesAreFromLabel = false
    /// The name of the other food that has the barcode just entered, which
    /// was refused.
    var takenBy: String?
    /// Edits the barcode of a scan's draft, when given.
    var onEdit: (() -> Void)?
    /// Removes the barcode from a scan's draft, when given.
    var onRemove: (() -> Void)?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The last lookup, kept so typing in the form doesn't repeat it.
    @State private var lookup: Lookup?

    private struct Lookup {
        let barcode: GTIN
        let source: BarcodeSourceInfo?
    }

    var body: some View {
        // Looked up before the section first shows, not after: on iPhone, a
        // Listed In row added while the section is still appearing leaves
        // the footer at its old one-line height, cut off (issue #417).
        let source = lookup?.barcode == barcode ? lookup?.source : findSource()
        Section {
            LabeledContent("Barcode") {
                Text(verbatim: barcode.displayCode)
                    .monospacedDigit()
                    .textSelection(.enabled)
            }
            .accessibilityIdentifier("food-barcode")
            // A new row for a corrected barcode: on macOS the selectable
            // text's accessibility element can keep the old value, which
            // VoiceOver would read.
            .id(barcode)
            if let source, !valuesAreFromLabel {
                LabeledContent("Listed In") {
                    Text(verbatim: "\(source.name) (\(source.licenceName))")
                        // Under its label, not beside it, at accessibility sizes.
                        .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
                }
                .accessibilityIdentifier("food-barcode-source")
            }
            if let takenBy {
                BarcodeTakenLabel(name: takenBy)
            }
            if let onEdit {
                Button("Edit Barcode…", systemImage: "pencil", action: onEdit)
                    .stacksIconAtAccessibilitySizes()
                    .accessibilityIdentifier("food-barcode-edit")
            }
            if let onRemove {
                Button("Remove Barcode", systemImage: "minus.circle", role: .destructive, action: onRemove)
                    .stacksIconAtAccessibilitySizes()
                    .accessibilityIdentifier("food-barcode-remove")
            }
        } footer: {
            if source != nil, valuesAreFromLabel {
                Text("Scanning this barcode finds this food. The product data has this barcode too. To use its values instead of the label’s, cancel, then scan or enter the barcode in Scan Food.")
            } else if source != nil {
                Text("Scanning this barcode finds this food. If you saved it from the product data, check its values against the label.")
            } else {
                Text("Scanning this barcode finds this food.")
            }
        }
        .task(id: barcode) {
            lookup = Lookup(barcode: barcode, source: findSource())
        }
    }

    private func findSource() -> BarcodeSourceInfo? {
        BarcodeFoodStore.bundledProduct(for: barcode, named: name, region: BarcodeRegion.current)?.source
    }
}

/// Why a barcode was refused: another food has it.
struct BarcodeTakenLabel: View {
    let name: String

    var body: some View {
        Label {
            Text("\(name) already has this barcode.")
        } icon: {
            Image(systemName: "exclamationmark.triangle")
        }
        .stacksIconAtAccessibilitySizes()
        .foregroundStyle(.secondary)
        .accessibilityIdentifier("food-barcode-taken")
    }
}
