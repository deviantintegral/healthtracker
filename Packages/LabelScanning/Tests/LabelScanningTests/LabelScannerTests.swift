import CoreGraphics
import Foundation
import FoundationModels
import HealthCore
import LabelScanEvaluation
@testable import LabelScanning
import Testing

/// The pipeline with stubbed OCR and model, so it runs on CI, which has no
/// Apple Intelligence.
struct LabelScannerTests {
    struct StubPages: PageReading {
        func read(_ image: CGImage) async throws -> RecognizedPage {
            RecognizedPage(transcript: "Nutrition Facts", tableRows: [["Calories 150"]])
        }
    }

    struct StubReader: LabelReader {
        var label: ScannedLabel
        var strategy = ReadingStrategy.guidedWithImages

        func read(_ input: LabelReaderInput) async throws -> LabelReading {
            // The model gets the OCR text alongside the photos.
            #expect(input.panelText.transcript == "Nutrition Facts")
            return LabelReading(scanned: label, strategy: strategy)
        }
    }

    struct FailingReader: LabelReader {
        struct QuotaReached: Error {}
        func read(_ input: LabelReaderInput) async throws -> LabelReading { throw QuotaReached() }
    }

    /// Reads the front from an 8-pixel-wide photo and the panel from any
    /// other: a name word ("Mango") is missing from the front's text, and the
    /// panel's Fat row disagrees with `cannedLabel`'s.
    struct DisagreeingPages: PageReading {
        func read(_ image: CGImage) async throws -> RecognizedPage {
            image.width == 8
                ? RecognizedPage(transcript: "Dole Pineapple Passion Cocktail")
                : RecognizedPage(transcript: "Nutrition Facts", tableRows: [["Fat / Lipides 8 g"]])
        }
    }

    static let widePhoto: LabelPhoto = {
        let context = CGContext(
            data: nil, width: 16, height: 8, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        return LabelPhoto(context.makeImage()!)
    }()

    static let photo: LabelPhoto = {
        let context = CGContext(
            data: nil, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        return LabelPhoto(context.makeImage()!)
    }()

    /// Energy disagrees with the macronutrients (4×35 + 9×5 = 185 kcal).
    static let cannedLabel = ScannedLabel(
        name: "Pineapple Passion Mango Cocktail",
        brand: "Dole",
        basis: "Per can (340 mL)",
        nutrients: [
            .init(name: "Calories", amount: "150", unit: ""),
            .init(name: "Fat / Lipides", amount: "5", unit: "g"),
            .init(name: "Carbohydrate / Glucides", amount: "35", unit: "g"),
            .init(name: "Protein / Protéines", amount: "0", unit: "g"),
        ]
    )

    @Test func scanProducesAFlaggedDraft() async throws {
        let scanner = LabelScanner(
            models: [ScanModel(tier: .onDevice, availability: .available, reader: StubReader(label: Self.cannedLabel))],
            pageReader: StubPages()
        )
        guard case .draft(let draft, let tier, let strategy) = await scanner.scan(front: Self.photo, panel: Self.photo) else {
            Issue.record("Expected a draft")
            return
        }
        #expect(tier == .onDevice)
        #expect(strategy == .guidedWithImages)
        #expect(draft.label.name == "Pineapple Passion Mango Cocktail")
        #expect(draft.label.basis == .serving(ServingSize(name: "can", milliliters: 340, kind: .serving)))
        #expect(draft.label.nutrients[.totalCarbohydrate] == 35)
        #expect(!draft.flags(for: .nutrient(.energy)).isEmpty)
    }

    @Test func theDraftIsCheckedAgainstThePhotosText() async {
        let scanner = LabelScanner(
            models: [ScanModel(tier: .onDevice, availability: .available, reader: ScanLanguageAndRepeatTests.LanguageReader())],
            pageReader: DisagreeingPages()
        )
        guard case .draft(let draft, _, _) = await scanner.scan(front: Self.photo, panel: Self.widePhoto) else {
            Issue.record("Expected a draft")
            return
        }
        #expect(draft.label.nutrients[.totalFat] == 8)
        #expect(draft.flags(for: .nutrient(.totalFat)).map(\.reason) == [.replacedFromText(read: 5, stated: 8)])
        #expect(draft.label.name == "Pineapple Passion Mango Cocktail")
        #expect(draft.flags(for: .name).map(\.reason) == [.notOnPackage(["Mango"])])
        #expect(draft.flags(for: .brand).isEmpty)
    }

    @Test func theReportCarriesTheOCRTextAndTheRawReading() async {
        let model = ScanModel(tier: .onDevice, availability: .available, reader: StubReader(label: Self.cannedLabel))
        let prepared = LabelScanner(models: [model], pageReader: StubPages()).prepare()
        prepared.update(front: nil, panel: Self.photo)
        let report = await LabelScanner(models: [model], pageReader: StubPages()).scan(prepared: prepared)
        #expect(report.frontText == RecognizedPage())
        #expect(report.panelText == RecognizedPage(transcript: "Nutrition Facts", tableRows: [["Calories 150"]]))
        #expect(report.reading == Self.cannedLabel)

        let failing = LabelScanner(models: [ScanModel(tier: .onDevice, availability: .available, reader: FailingReader())], pageReader: StubPages())
        let failed = failing.prepare()
        failed.update(front: nil, panel: Self.photo)
        let failure = await failing.scan(prepared: failed)
        #expect(failure.panelText.transcript == "Nutrition Facts")
        #expect(failure.reading == nil)
    }

    @Test func unavailableModelFallsBackWithAReason() async {
        let scanner = LabelScanner(
            models: [ScanModel(tier: .onDevice, availability: .unavailable(.appleIntelligenceNotEnabled), reader: StubReader(label: Self.cannedLabel))],
            pageReader: StubPages()
        )
        guard case .unavailable(let reason) = await scanner.scan(front: nil, panel: Self.photo) else {
            Issue.record("Expected unavailable")
            return
        }
        #expect(reason == .appleIntelligenceNotEnabled)
        #expect(reason.canOpenSettings)
    }

    /// Before anything is read, the notice says the photos wait; after a read
    /// that couldn’t happen, `message` says the label wasn’t read.
    @Test func everyReasonSaysWhatHappensBeforeAndAfterReading() {
        let reasons: [ScanUnavailableReason] = [.deviceNotEligible, .appleIntelligenceNotEnabled, .modelNotReady, .other]
        for reason in reasons {
            #expect(reason.messageBeforeReading.hasSuffix("The photos will wait in To Review."))
            #expect(!reason.messageBeforeReading.contains("wasn’t read"))
            #expect(reason.message.contains("wasn’t read"))
        }
    }

    @Test func privateCloudComputeFailureFallsBackToOnDevice() async {
        let scanner = LabelScanner(
            models: [
                ScanModel(tier: .privateCloudCompute, availability: .available, reader: FailingReader()),
                ScanModel(tier: .onDevice, availability: .available, reader: StubReader(label: Self.cannedLabel, strategy: .transcribeThenGenerate)),
            ],
            pageReader: StubPages()
        )
        guard case .draft(_, let tier, let strategy) = await scanner.scan(front: Self.photo, panel: Self.photo) else {
            Issue.record("Expected a draft")
            return
        }
        #expect(tier == .onDevice)
        #expect(strategy == .transcribeThenGenerate)
    }

    @Test func failuresAndMissingPhotosAreReported() async {
        let failing = LabelScanner(models: [ScanModel(tier: .onDevice, availability: .available, reader: FailingReader())], pageReader: StubPages())
        guard case .failed = await failing.scan(front: Self.photo, panel: nil) else {
            Issue.record("Expected failed")
            return
        }
        guard case .failed = await failing.scan(front: nil, panel: nil) else {
            Issue.record("Expected failed without photos")
            return
        }
    }
}

/// The app's language reaches the model, and repeat scans are compared.
struct ScanLanguageAndRepeatTests {
    /// Records the language each reading was asked for.
    final class LanguageReader: LabelReader, @unchecked Sendable {
        private let lock = NSLock()
        private var languages: [ScanLanguage] = []

        var seen: [ScanLanguage] { lock.withLock { languages } }

        func read(_ input: LabelReaderInput) async throws -> LabelReading {
            lock.withLock { languages.append(input.language) }
            return LabelReading(scanned: LabelScannerTests.cannedLabel, strategy: .guidedWithImages)
        }
    }

    /// Answers differently on each call, as random sampling did: on the
    /// second scan the name is in French and Calories is missing.
    final class VaryingReader: LabelReader, @unchecked Sendable {
        private let lock = NSLock()
        private var calls = 0

        func read(_ input: LabelReaderInput) async throws -> LabelReading {
            let call = lock.withLock {
                calls += 1
                return calls
            }
            var label = LabelScannerTests.cannedLabel
            if call == 2 {
                label.name = "Cocktail ananas passion mangue"
                label.nutrients.removeAll { $0.name == "Calories" }
            }
            return LabelReading(scanned: label, strategy: .guidedWithImages)
        }
    }

    @Test func theScannerPassesItsLanguageToTheReader() async {
        let reader = LanguageReader()
        let french = ScanLanguage(identifier: "fr-CA")
        let model = ScanModel(tier: .onDevice, availability: .available, reader: reader)
        _ = await LabelScanner(models: [model], pageReader: LabelScannerTests.StubPages(), language: french)
            .scan(front: LabelScannerTests.photo, panel: LabelScannerTests.photo)
        _ = await LabelScanner(models: [model], pageReader: LabelScannerTests.StubPages())
            .scan(front: nil, panel: LabelScannerTests.photo)
        #expect(reader.seen == [french, .english])
    }

    @Test func theInstructionsNameTheScanLanguage() {
        typealias Reader = FoundationModelLabelReader<SystemLanguageModel>
        let english = Reader.instructions(for: .english)
        #expect(english.contains("Give the product name in English, as a shopper would say it: the product line first, then the variety or flavour"))
        #expect(english.contains("using only words printed on the package"))
        #expect(english.contains("in two languages, use the English one."))
        let french = Reader.instructions(for: ScanLanguage(identifier: "fr"))
        #expect(french.contains("Give the product name in French, as a shopper would say it"))
        #expect(french.contains("Give the basis as printed in French."))
        // Nutrient rows keep their English names whatever the language.
        #expect(french.contains("give each nutrient once, using the English name"))
    }

    /// A product named in the model's text can leak into its answer (#175),
    /// so neither the instructions nor the guides name a fixture's.
    @Test func theModelsTextNamesNoFixtureProduct() throws {
        let schema = String(decoding: try JSONEncoder().encode(GeneratedLabel.generationSchema), as: UTF8.self)
        // The schema carries the guides, so the search below covers them.
        #expect(schema.contains("Brand name. If it is printed in two languages"))
        let text = FoundationModelLabelReader<SystemLanguageModel>.instructions(for: .english) + schema
        let brands = try Fixtures.products().compactMap { try ExpectedValues.load($0).brand }
        #expect(!brands.isEmpty)
        for brand in brands {
            #expect(!text.localizedCaseInsensitiveContains(brand), "\(brand) is in the model's text")
        }
    }

    @Test func repeatScansListTheFieldsThatDiffered() async {
        // The pages state no nutrient, which would fill the missing Calories.
        let scanner = LabelScanner(
            models: [ScanModel(tier: .onDevice, availability: .available, reader: VaryingReader())],
            pageReader: VaryingPages(rows: false)
        )
        let scans = await RepeatScans.scan(
            times: 3, scanner: scanner,
            front: LabelScannerTests.photo, panel: LabelScannerTests.photo
        )
        #expect(scans.runs.count == 3)
        #expect(scans.ocrIdentical)
        #expect(!scans.draftsIdentical)
        let differences = scans.differences
        #expect(differences.first { $0.field == "name" }?.values == [
            "Pineapple Passion Mango Cocktail", "Cocktail ananas passion mangue", "Pineapple Passion Mango Cocktail",
        ])
        #expect(differences.first { $0.field == Nutrient.energy.rawValue }?.values == ["150.0", "–", "150.0"])
        #expect(!differences.map(\.field).contains("brand"))
        let report = scans.report.joined(separator: "\n")
        #expect(report.contains("Drafts identical: no."))
        #expect(report.contains("| name | Pineapple Passion Mango Cocktail | Cocktail ananas passion mangue | Pineapple Passion Mango Cocktail |"))
    }

    /// Reads "Sodium 170 mg" the first time and "Sodium 110 mg" after.
    final class VaryingPages: PageReading, @unchecked Sendable {
        private let lock = NSLock()
        private var calls = 0
        private let rows: Bool

        init(rows: Bool = true) {
            self.rows = rows
        }

        func read(_ image: CGImage) async throws -> RecognizedPage {
            let call = lock.withLock {
                calls += 1
                return calls
            }
            return RecognizedPage(
                transcript: "Nutrition Facts", tableRows: rows ? [["Sodium \(call == 1 ? 170 : 110) mg"]] : []
            )
        }
    }

    @Test func repeatScansAreRecordedAndWrongFieldsAttributed() async throws {
        let model = ScanModel(tier: .onDevice, availability: .available, reader: VaryingReader())
        let scans = await RepeatScans.scan(
            times: 2, scanner: LabelScanner(models: [model], pageReader: VaryingPages()),
            front: nil, panel: LabelScannerTests.photo
        )
        #expect(!scans.ocrIdentical)

        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let recording = scans.recording(macOS: "27.0", language: .english)
        try recording.save(to: folder)
        #expect(try ScanRecording.load(folder) == recording)
        #expect(recording.runs.map(\.strategy) == ["guidedWithImages", "guidedWithImages"])
        #expect(recording.runs[0].reading == LabelScannerTests.cannedLabel)
        #expect(recording.runs[0].panel.tableRows == [["Sodium 170 mg"]])

        // Every run is scored: the second one has no Calories.
        let expected = ExpectedValues(
            status: .draft, name: "Pineapple Passion Mango Cocktail", brand: "Dole", basis: .serving,
            servingMilliliters: 340, nutrients: ["energy": 150, "sodium": 170]
        )
        let score = FixtureScore(product: "stub", drafts: scans.runs.map(\.draft), expected: expected)
        #expect(score.wrongFields.map(\.key) == ["name", "energy", "sodium"])
        let report = (Attribution.report(score: score, recording: recording, expected: expected)
            + [""] + recording.ocrDifferenceReport).joined(separator: "\n")
        print(report)
        // The first run's Sodium is filled from its text, so only the
        // second's (misread as 110) is wrong.
        #expect(report.contains("| sodium | 2 | model | Sodium 110 mg | none |"))
        #expect(report.contains("| panel | table | Sodium 110 mg | 2 |"))
    }

    /// OCR and a model that take a fixed time.
    struct SlowPages: PageReading {
        func read(_ image: CGImage) async throws -> RecognizedPage {
            try await Task.sleep(for: .seconds(1))
            return RecognizedPage(transcript: "Nutrition Facts")
        }
    }

    struct SlowReader: LabelReader {
        func read(_ input: LabelReaderInput) async throws -> LabelReading {
            try await Task.sleep(for: .milliseconds(100))
            return LabelReading(scanned: LabelScannerTests.cannedLabel, strategy: .guidedWithImages)
        }
    }

    @Test func repeatScansTimeEachStageBeforeAndAfterReadLabel() async {
        let scanner = LabelScanner(
            models: [ScanModel(tier: .onDevice, availability: .available, reader: SlowReader())],
            pageReader: SlowPages()
        )
        let scans = await RepeatScans.scan(
            times: 2, scanner: scanner,
            front: LabelScannerTests.photo, panel: LabelScannerTests.photo
        )
        for run in scans.runs {
            let timing = run.timing
            // OCR (1 s) finished before Read Label, so the wait is the
            // model's 100 ms and not the OCR's.
            #expect(timing.frontOCR.map { $0 >= .seconds(1) } == true)
            #expect(timing.panelOCR.map { $0 >= .seconds(1) } == true)
            #expect(timing.beforeReadLabel >= .seconds(1))
            #expect(timing.model >= .milliseconds(100))
            #expect(timing.afterReadLabel >= timing.model)
            #expect(timing.afterReadLabel < timing.model + .milliseconds(800), "Read Label waited for OCR")
            #expect(timing.modelRequests.map(\.strategy) == [.guidedWithImages])
            #expect(timing.promptBudget == nil, "This reader has no separate prompt budget")
            #expect(timing.draft != nil)
            #expect(run.summary.hasPrefix("onDevice, guidedWithImages, \(RepeatScans.Run.format(timing.afterReadLabel)) s after Read Label (before: "))
        }

        let averages = RepeatScans.stageAverages(scans.runs)
        #expect(averages.map(\.stage) == [
            "Front OCR", "Panel OCR", "Model", "Draft", "Before Read Label", "After Read Label (the wait)", "Total",
        ])
        #expect(averages.allSatisfy { $0.runs == 2 })
        let after = scans.runs.map(\.timing.afterReadLabel.seconds).reduce(0, +) / 2
        #expect(averages.first { $0.stage == "After Read Label (the wait)" }?.seconds == after)
        let table = RepeatScans.timingReport(scans.runs).joined(separator: "\n")
        #expect(table.contains("| After Read Label (the wait) | \(String(format: "%.2f", after)) | 2 |"))
    }

    @Test func repeatScansOfAConstantReaderAreIdentical() async {
        let scanner = LabelScanner(
            models: [ScanModel(tier: .onDevice, availability: .available, reader: LabelScannerTests.StubReader(label: LabelScannerTests.cannedLabel))],
            pageReader: LabelScannerTests.StubPages()
        )
        let scans = await RepeatScans.scan(
            times: 3, scanner: scanner,
            front: LabelScannerTests.photo, panel: LabelScannerTests.photo
        )
        #expect(scans.ocrIdentical)
        #expect(scans.draftsIdentical)
        #expect(scans.differences.isEmpty)
        #expect(scans.report.joined(separator: "\n").contains("Drafts identical: yes."))
    }
}

struct ModelTierSelectorTests {
    @Test func prefersPrivateCloudComputeOnlyWhenSuppliedAndAvailable() throws {
        #expect(try ModelTierSelector.tiers(privateCloudCompute: nil, onDevice: .available).get() == [.onDevice])
        #expect(try ModelTierSelector.tiers(privateCloudCompute: .available, onDevice: .available).get() == [.privateCloudCompute, .onDevice])
        #expect(try ModelTierSelector.tiers(privateCloudCompute: .unavailable(.other), onDevice: .available).get() == [.onDevice])
        #expect(try ModelTierSelector.tiers(privateCloudCompute: .available, onDevice: .unavailable(.modelNotReady)).get() == [.privateCloudCompute])
    }

    @Test func reportsTheOnDeviceReasonWhenNothingRuns() {
        #expect(ModelTierSelector.tiers(privateCloudCompute: nil, onDevice: .unavailable(.deviceNotEligible)) == .failure(.deviceNotEligible))
        #expect(ModelTierSelector.tiers(privateCloudCompute: .unavailable(.other), onDevice: .unavailable(.modelNotReady)) == .failure(.modelNotReady))
    }
}

struct PromptBudgetTests {
    @Test func candidatesDropTheFrontBeforeThePanel() {
        let plans = PromptBudget.candidates(hasFront: true, hasPanel: true, panelHasTable: false)
        #expect(plans.map(\.includeFront) == [true, true, true, false, false, false, false])
        #expect(plans.map(\.maxImageSide) == [nil, 1024, 768, nil, 1024, 768, nil])
        #expect(plans.last == .textOnly)
        // With a table from OCR, photos start downscaled.
        #expect(PromptBudget.candidates(hasFront: false, hasPanel: true, panelHasTable: true).map(\.maxImageSide) == [1024, 768, nil])
        #expect(PromptBudget.candidates(hasFront: true, hasPanel: false, panelHasTable: false).allSatisfy { !$0.includePanel })
    }

    @Test func choosesTheFirstPlanThatFits() async {
        let plans = PromptBudget.candidates(hasFront: true, hasPanel: true, panelHasTable: false)
        // Each photo costs more the larger it is; text costs 500.
        func cost(_ plan: PromptPlan) -> Int {
            let perImage = switch plan.maxImageSide {
            case nil: 4_000
            case 1024?: 2_500
            default: 1_500
            }
            return 500 + perImage * ((plan.includeFront ? 1 : 0) + (plan.includePanel ? 1 : 0))
        }
        // 8,192 − 2,000 reserved = 6,192: both photos at 1024 (5,500) fit.
        let chosen = await PromptBudget.choose(from: plans, contextSize: 8_192) { cost($0) }
        #expect(chosen == PromptPlan(includeFront: true, includePanel: true, maxImageSide: 1024))
        // 4,096 − 2,000 = 2,096: only the panel at 768 (2,000) fits.
        let small = await PromptBudget.choose(from: plans, contextSize: 4_096) { cost($0) }
        #expect(small == PromptPlan(includeFront: false, includePanel: true, maxImageSide: 768))
        let tiny = await PromptBudget.choose(from: plans, contextSize: 2_000) { cost($0) }
        #expect(tiny == .textOnly)
    }

    @Test func countingFailureUsesTheSmallestPlanWithAPhoto() async {
        struct CannotCount: Error {}
        let plans = PromptBudget.candidates(hasFront: true, hasPanel: true, panelHasTable: false)
        let chosen = await PromptBudget.choose(from: plans, contextSize: 8_192) { _ in throw CannotCount() }
        #expect(chosen == PromptPlan(includeFront: false, includePanel: true, maxImageSide: 768))
    }
}
