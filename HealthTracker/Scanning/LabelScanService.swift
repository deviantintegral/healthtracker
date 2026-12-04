import CoreGraphics
import Foundation
import HealthCore
import LabelScanning
#if HEALTHTRACKER_PCC
import FoundationModels
#endif

/// The photos of one scan. They stay in memory only: the panel is never
/// stored, and saving keeps just a small thumbnail of the front.
struct ScanPhotos {
    var front: CGImage?
    var panel: CGImage?

    var isEmpty: Bool { front == nil && panel == nil }
}

/// Why the form wasn't filled in by the scan.
struct ScanNotice {
    var message: String
    /// Whether Settings can fix it (Apple Intelligence turned off).
    var canOpenSettings: Bool
}

/// What the review form shows after a scan.
struct ScanReview {
    var draft: FoodDraft
    var flags: [LabelFlag]
    var photos: ScanPhotos
    var notice: ScanNotice?
}

/// Runs label scans for the app. AI output only ever pre-fills the food
/// form; the user reviews it and saves.
@MainActor
enum LabelScanService {
    /// Launch argument UI tests pass to replace OCR and the model with a
    /// canned reading, so scans work on CI and the Simulator.
    static let stubArgument = "-stub-label-scanner"

    static var isStubbed: Bool { ProcessInfo.processInfo.arguments.contains(stubArgument) }

    static func review(of photos: ScanPhotos) async -> ScanReview {
        let outcome = await makeScanner().scan(front: photos.front.map(LabelPhoto.init), panel: photos.panel.map(LabelPhoto.init))
        switch outcome {
        case .draft(let draft, _, _):
            return ScanReview(draft: FoodDraft(labelDraft: draft), flags: draft.flags, photos: photos)
        case .unavailable(let reason):
            return ScanReview(draft: FoodDraft(), flags: [], photos: photos, notice: ScanNotice(message: reason.message, canOpenSettings: reason.canOpenSettings))
        case .failed(let message):
            return ScanReview(draft: FoodDraft(), flags: [], photos: photos, notice: ScanNotice(message: message, canOpenSettings: false))
        }
    }

    private static func makeScanner() -> LabelScanner {
        if isStubbed {
            return LabelScanner(
                models: [ScanModel(tier: .onDevice, availability: .available, reader: StubLabelReader())],
                pageReader: StubPageReader()
            )
        }
        var models = [ScanModel.onDevice()]
        #if HEALTHTRACKER_PCC
        models.insert(privateCloudComputeModel(), at: 0)
        #endif
        return LabelScanner(models: models)
    }

    #if HEALTHTRACKER_PCC
    /// Apple's server model. Only compiled into builds with
    /// `HEALTHTRACKER_PCC = YES`, which also add its entitlement.
    private static func privateCloudComputeModel() -> ScanModel {
        let model = PrivateCloudComputeLanguageModel()
        let availability: ModelAvailability = switch model.availability {
        case .available: .available
        case .unavailable(.deviceNotEligible): .unavailable(.deviceNotEligible)
        default: .unavailable(.other)
        }
        return ScanModel(
            tier: .privateCloudCompute,
            availability: availability,
            reader: FoundationModelLabelReader(model: model, contextSize: model.contextSize, tokenCount: nil)
        )
    }
    #endif

    /// Plain coloured images that stand in for photos in stub mode.
    static func samplePhotos() -> ScanPhotos {
        ScanPhotos(front: solidImage(red: 0.95, green: 0.75, blue: 0.3), panel: solidImage(red: 0.95, green: 0.95, blue: 0.95))
    }

    private static func solidImage(red: CGFloat, green: CGFloat, blue: CGFloat) -> CGImage? {
        guard let context = CGContext(
            data: nil, width: 300, height: 400, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.setFillColor(red: red, green: green, blue: blue, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 300, height: 400))
        return context.makeImage()
    }
}

/// A canned reading for UI tests: Dole's panel, with fat misread as 5 g so
/// the energy check flags it (4×35 + 9×5 = 185 kcal, label says 150), and
/// the brand reported as uncertain so a flag shows at the top of the form.
private struct StubLabelReader: LabelReader {
    func read(_ input: LabelReaderInput) async throws -> LabelReading {
        LabelReading(
            scanned: ScannedLabel(
                name: "Pineapple Passion Mango Cocktail",
                brand: "Dole",
                netQuantity: "340 mL",
                basis: "Per can (340 mL)",
                nutrients: [
                    .init(name: "Calories", amount: "150", unit: ""),
                    .init(name: "Fat / Lipides", amount: "5", unit: "g"),
                    .init(name: "Carbohydrate / Glucides", amount: "35", unit: "g"),
                    .init(name: "Sugars / Sucres", amount: "33", unit: "g"),
                    .init(name: "Protein / Protéines", amount: "0.3", unit: "g"),
                    .init(name: "Sodium", amount: "10", unit: "mg"),
                ],
                uncertainFields: ["brand"]
            ),
            strategy: .guidedWithImages
        )
    }
}

private struct StubPageReader: PageReading {
    func read(_ image: CGImage) async throws -> RecognizedPage { RecognizedPage() }
}

extension FoodDraft {
    /// A draft pre-filled from a scan. An unread basis stays per serving.
    init(labelDraft: LabelDraft) {
        let label = labelDraft.label
        self.init(
            name: label.name,
            brand: label.brand,
            labelBasis: label.basis ?? .serving(ServingSize(name: String(localized: "1 serving"))),
            servingSizes: label.servingSizes,
            nutrients: label.nutrients
        )
    }
}
