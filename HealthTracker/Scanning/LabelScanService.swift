import CoreGraphics
import CoreText
import Foundation
import HealthCore
import LabelScanning
import os
#if HEALTHTRACKER_PCC
import FoundationModels
#endif

/// The photos of one scan, in memory. Scan Food never stores them: saving
/// keeps just a small thumbnail of the front. A barcode scan read in the
/// background keeps them on its `PendingScan` until it's reviewed
/// (`ScanPhotoData`).
typealias ScanPhotos = ScanSlots<CGImage>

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
    nonisolated static let stubArgument = "-stub-label-scanner"

    nonisolated static var isStubbed: Bool { ProcessInfo.processInfo.arguments.contains(stubArgument) }

    /// Starts a scan when Scan Food reaches its photo step (plan 56): the on-device model
    /// is prewarmed, and `update(_:with:)` reads each photo as it's added.
    static func prepareScan() -> PreparedLabelScan {
        makeScanner().prepare()
    }

    /// Tells a prepared scan which photos are in the slots.
    static func update(_ prepared: PreparedLabelScan, with photos: ScanPhotos) {
        prepared.update(front: photos.front.map(LabelPhoto.init), panel: photos.panel.map(LabelPhoto.init))
    }

    /// Read Label for a prepared scan: reads `photos` with whatever early
    /// work on them is done. The scanner is made now, so a model that
    /// became available since the sheet opened reads it. Cancelling the
    /// task cancels the scan.
    static func review(of photos: ScanPhotos, prepared: PreparedLabelScan) async -> ScanReview {
        update(prepared, with: photos)
        let report = await makeScanner().scan(prepared: prepared)
        return review(of: report.outcome, photos: photos)
    }

    private static func review(of outcome: ScanOutcome, photos: ScanPhotos) -> ScanReview {
        switch outcome {
        case .draft(let draft, _, _):
            return ScanReview(draft: FoodDraft(labelDraft: draft), flags: draft.flags, photos: photos)
        case .unavailable(let reason):
            return ScanReview(draft: FoodDraft(), flags: [], photos: photos, notice: ScanNotice(message: reason.message, canOpenSettings: reason.canOpenSettings))
        case .failed(let message):
            return ScanReview(draft: FoodDraft(), flags: [], photos: photos, notice: ScanNotice(message: message, canOpenSettings: false))
        }
    }

    /// With the stub, UI tests pass this to see Apple Intelligence as
    /// turned off.
    static let stubIntelligenceOffArgument = "-stub-apple-intelligence-off"

    /// With the stub, `-stub-photo-barcode <digits>` makes every photo show
    /// that barcode to `BarcodeReader`, so UI tests can cover a barcode in
    /// a skipped scan's photos. Without it, stubbed photos show none.
    nonisolated static let stubPhotoBarcodeArgument = "-stub-photo-barcode"

    nonisolated static var stubPhotoBarcode: GTIN? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: stubPhotoBarcodeArgument), arguments.indices.contains(index + 1) else { return nil }
        return GTIN(arguments[index + 1])
    }

    private static var stubAvailability: ModelAvailability {
        ProcessInfo.processInfo.arguments.contains(stubIntelligenceOffArgument) ? .unavailable(.appleIntelligenceNotEnabled) : .available
    }

    /// Why a label can't be read on this device right now, or `nil` when it
    /// can. Background scans still queue: their photos wait for review.
    static var unavailableReason: ScanUnavailableReason? {
        let models = scanModels()
        let selection = ModelTierSelector.tiers(
            privateCloudCompute: models.first { $0.tier == .privateCloudCompute }?.availability,
            onDevice: models.first { $0.tier == .onDevice }?.availability ?? .unavailable(.other)
        )
        if case .failure(let reason) = selection { return reason }
        return nil
    }

    /// Reads a pending scan's photos, for storing on the scan until the
    /// user reviews it.
    static func result(of photos: ScanPhotos) async -> PendingScanResult {
        switch await makeScanner().scan(front: photos.front.map(LabelPhoto.init), panel: photos.panel.map(LabelPhoto.init)) {
        case .draft(let draft, _, _):
            .draft(draft)
        case .unavailable(let reason):
            .unavailable(message: reason.message, canOpenSettings: reason.canOpenSettings)
        case .failed(let message):
            .failed(message: message)
        }
    }

    /// The review form for a pending scan's stored result.
    static func review(of result: PendingScanResult?, photos: ScanPhotos) -> ScanReview {
        switch result {
        case .draft(let draft):
            return ScanReview(draft: FoodDraft(labelDraft: draft), flags: draft.flags, photos: photos)
        case .unavailable(let message, let canOpenSettings):
            return ScanReview(draft: FoodDraft(), flags: [], photos: photos, notice: ScanNotice(message: message, canOpenSettings: canOpenSettings))
        case .failed(let message):
            return ScanReview(draft: FoodDraft(), flags: [], photos: photos, notice: ScanNotice(message: message, canOpenSettings: false))
        case nil:
            return ScanReview(
                draft: FoodDraft(), flags: [], photos: photos,
                notice: ScanNotice(message: String(localized: "The label hasn’t been read yet. Fill in the form from the photos."), canOpenSettings: false)
            )
        }
    }

    private static func makeScanner() -> LabelScanner {
        if isStubbed {
            return LabelScanner(models: scanModels(), pageReader: StubPageReader(), language: scanLanguage, signposter: signposter)
        }
        return LabelScanner(models: scanModels(), language: scanLanguage, signposter: signposter)
    }

    /// Each scan stage as an interval in Instruments' os_signpost track.
    private static let signposter = OSSignposter(subsystem: "ca.furrypaws.healthtracker", category: "LabelScanning")

    /// The app's own language, which a scan prefers for the product name:
    /// the bundle's preferred localization, so English until the app is
    /// localized. Not the device's language: the user asked for the app's
    /// (#163).
    static var scanLanguage: ScanLanguage {
        ScanLanguage(identifier: Bundle.main.preferredLocalizations.first { $0 != "Base" })
    }

    /// The models label scanning, recipe import and menu import may use: the
    /// on-device model, Private Cloud Compute first in builds with it, or
    /// canned readers in stub mode.
    static func scanModels(stubbed: Bool = isStubbed) -> [ScanModel] {
        if stubbed {
            return [ScanModel(
                tier: .onDevice,
                availability: stubAvailability,
                reader: StubLabelReader(),
                recipeReader: RecipeImportSamples.StubRecipeReader(),
                recipeNameSuggester: StubRecipeNameSuggester(),
                menuHeaderReader: StubMenuHeaderReader()
            )]
        }
        var models = [ScanModel.onDevice()]
        #if HEALTHTRACKER_PCC
        models.insert(privateCloudComputeModel(), at: 0)
        #endif
        return models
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
            reader: FoundationModelLabelReader(model: model, contextSize: model.contextSize, tokenCount: nil),
            recipeReader: FoundationModelRecipeReader(model: model, contextSize: model.contextSize, tokenCount: nil)
        )
    }
    #endif

    /// Drawn stand-ins for photos in stub mode: a can front with the
    /// product's name and a plain Nutrition Facts panel, so screenshots and
    /// the saved thumbnail look like a real scan.
    static func samplePhotos() -> ScanPhotos {
        ScanPhotos(front: sampleFront(), panel: samplePanel())
    }

    private static func sampleFront() -> CGImage? {
        drawSample(width: 360, height: 480) { context in
            let colors = [
                CGColor(red: 0.98, green: 0.80, blue: 0.20, alpha: 1),
                CGColor(red: 0.95, green: 0.45, blue: 0.20, alpha: 1),
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 480), end: CGPoint(x: 0, y: 0), options: [])
            }
            context.setFillColor(CGColor(red: 0.85, green: 0.10, blue: 0.15, alpha: 1))
            context.fillEllipse(in: CGRect(x: 60, y: 300, width: 240, height: 110))
            let dark = CGColor(red: 0.15, green: 0.15, blue: 0.15, alpha: 1)
            drawText("Dole", size: 64, bold: true, color: CGColor(red: 1, green: 1, blue: 1, alpha: 1), centeredAt: 335, width: 360, in: context)
            drawText("Pineapple Passion", size: 30, bold: true, color: dark, centeredAt: 220, width: 360, in: context)
            drawText("Mango Cocktail", size: 30, bold: true, color: dark, centeredAt: 180, width: 360, in: context)
            drawText("340 mL", size: 22, bold: false, color: dark, centeredAt: 40, width: 360, in: context)
        }
    }

    private static func samplePanel() -> CGImage? {
        drawSample(width: 360, height: 480) { context in
            let black = CGColor(red: 0, green: 0, blue: 0, alpha: 1)
            context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 360, height: 480))
            context.setStrokeColor(black)
            context.setLineWidth(3)
            context.stroke(CGRect(x: 20, y: 20, width: 320, height: 440))
            let rows: [(String, CGFloat, Bool)] = [
                ("Nutrition Facts", 28, true), ("Per can (340 mL)", 18, false), ("Calories 150", 24, true),
                ("Fat 0 g", 18, false), ("Carbohydrate 35 g", 18, false), ("Sugars 33 g", 18, false),
                ("Protein 0.3 g", 18, false), ("Sodium 10 mg", 18, false), ("Potassium 75 mg", 18, false),
            ]
            var baseline: CGFloat = 420
            for (text, size, bold) in rows {
                drawText(text, size: size, bold: bold, color: black, leftAt: 36, baseline: baseline, in: context)
                baseline -= size + 18
            }
        }
    }

    static func drawSample(width: Int, height: Int, _ draw: (CGContext) -> Void) -> CGImage? {
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        draw(context)
        return context.makeImage()
    }

    private static func textLine(_ text: String, size: CGFloat, bold: Bool, color: CGColor) -> CTLine {
        let font = CTFontCreateUIFontForLanguage(bold ? .emphasizedSystem : .system, size, nil)
            ?? CTFontCreateWithName("Helvetica" as CFString, size, nil)
        let attributes = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        ] as [NSAttributedString.Key: Any]
        return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
    }

    private static func drawText(
        _ text: String, size: CGFloat, bold: Bool, color: CGColor,
        centeredAt baseline: CGFloat, width: CGFloat, in context: CGContext
    ) {
        let line = textLine(text, size: size, bold: bold, color: color)
        let lineWidth = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        context.textPosition = CGPoint(x: (width - lineWidth) / 2, y: baseline)
        CTLineDraw(line, context)
    }

    static func drawText(
        _ text: String, size: CGFloat, bold: Bool, color: CGColor,
        leftAt x: CGFloat, baseline: CGFloat, in context: CGContext
    ) {
        context.textPosition = CGPoint(x: x, y: baseline)
        CTLineDraw(textLine(text, size: size, bold: bold, color: color), context)
    }
}

/// A canned reading for UI tests: Dole's panel, with fat misread as 5 g so
/// the energy check flags it (4×35 + 9×5 = 185 kcal, label says 150), and
/// the brand reported as uncertain so a flag shows at the top of the form.
/// It answers after the delay given by `-stub-label-read-delay <seconds>`
/// (none by default), so a test can see a scan while it is reading.
private struct StubLabelReader: LabelReader {
    static let delayKey = "stub-label-read-delay"

    func read(_ input: LabelReaderInput) async throws -> LabelReading {
        let delay = UserDefaults.standard.double(forKey: Self.delayKey)
        if delay > 0 { try await Task.sleep(for: .seconds(delay)) }
        return LabelReading(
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

/// A canned recipe name for UI tests, after the delay given by
/// `-stub-recipe-name-delay <seconds>` (none by default), so a test can type
/// before it arrives.
private struct StubRecipeNameSuggester: RecipeNameSuggester {
    static let name = "Peanut Butter Toast Plate"
    static let delayKey = "stub-recipe-name-delay"

    func suggestName(for foods: [String]) async throws -> String? {
        let delay = UserDefaults.standard.double(forKey: Self.delayKey)
        if delay > 0 { try await Task.sleep(for: .seconds(delay)) }
        return Self.name
    }
}

/// No text, unless `-stub-label-ocr-text YES` (with `-stub-label-scanner
/// YES`) is passed: then both photos read as `samplePage`, so the draft is
/// checked against it.
private struct StubPageReader: PageReading {
    static let textKey = "stub-label-ocr-text"

    /// One page for both photos (the reader can't tell them apart): the
    /// front's lines, without the name's "Passion", and the Dole can's table,
    /// which differs from `StubLabelReader`'s reading in two rows (fat, and
    /// potassium, which the reading lacks).
    private static let samplePage = RecognizedPage(
        prominentLines: ["Dole", "Pineapple Mango Cocktail"],
        tableRows: [
            ["Calories 150"], ["Fat / Lipides 0 g"], ["Carbohydrate / Glucides 35 g"], ["Sugars / Sucres 33 g"],
            ["Protein / Protéines 0.3 g"], ["Sodium 10 mg"], ["Potassium 75 mg"],
        ]
    )

    func read(_ image: CGImage) async throws -> RecognizedPage {
        UserDefaults.standard.bool(forKey: Self.textKey) ? Self.samplePage : RecognizedPage()
    }
}

extension FoodDraft {
    /// A draft pre-filled from a scan. An unread basis stays per serving.
    init(labelDraft: LabelDraft) {
        let label = labelDraft.label
        self.init(
            name: label.name,
            brand: label.brand,
            labelBasis: label.basis ?? .serving(ServingSize(name: String(localized: "1 serving"), kind: .serving)),
            servingSizes: label.servingSizes,
            nutrients: label.nutrients
        )
    }
}
