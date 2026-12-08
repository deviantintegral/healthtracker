import CoreGraphics
import Foundation
import FoundationModels
import HealthCore
import LabelScanning
import Synchronization
import Testing

/// Scans prepared before Read Label (plan 56), with stubbed OCR and models
/// whose timing the tests control: early work is used when it's still
/// current, and stale or cancelled work never reaches the model.
struct PreparedLabelScanTests {
    /// Holds work back until a test opens it. Waiting notices cancellation,
    /// as Vision and the model do.
    final class Gate: Sendable {
        private let isOpen = Mutex(false)

        func open() { isOpen.withLock { $0 = true } }

        func wait() async {
            while !isOpen.withLock({ $0 }), !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(2))
            }
        }
    }

    /// OCR that reads "photo <width>" from a photo, so a test can tell
    /// which photo the text came from. Photos with a gate wait for it.
    final class Pages: PageReading {
        private let gates: [Int: Gate]
        private let log = Mutex((started: [Int](), cancelled: [Int]()))

        init(gates: [Int: Gate] = [:]) {
            self.gates = gates
        }

        var started: [Int] { log.withLock { $0.started } }
        var cancelled: [Int] { log.withLock { $0.cancelled } }

        func read(_ image: CGImage) async throws -> RecognizedPage {
            log.withLock { $0.started.append(image.width) }
            await gates[image.width]?.wait()
            if Task.isCancelled {
                log.withLock { $0.cancelled.append(image.width) }
                throw CancellationError()
            }
            return RecognizedPage(transcript: "photo \(image.width)", prominentLines: ["photo \(image.width)"])
        }
    }

    /// What a model was given: each slot's photo width and OCR text.
    struct Seen: Equatable, CustomStringConvertible {
        var front: Int?
        var panel: Int?
        var frontText: String
        var panelText: String

        init(_ input: LabelReaderInput) {
            front = input.front?.image.width
            panel = input.panel?.image.width
            frontText = input.frontText.transcript
            panelText = input.panelText.transcript
        }

        init(front: Int?, panel: Int?) {
            self.front = front
            self.panel = panel
            frontText = front.map { "photo \($0)" } ?? ""
            panelText = panel.map { "photo \($0)" } ?? ""
        }

        var description: String { "\(front.map(String.init) ?? "-")/\(panel.map(String.init) ?? "-")" }
    }

    /// A model that records its inputs, and with `preparing` works in
    /// stages as the Foundation Models reader does.
    final class Reader: LabelReader {
        private let gate: Gate?
        private let preparing: Bool
        private let log = Mutex((events: [String](), seen: [Seen](), cancelled: false))

        init(gate: Gate? = nil, preparing: Bool = false) {
            self.gate = gate
            self.preparing = preparing
        }

        var events: [String] { log.withLock { $0.events } }
        var seen: [Seen] { log.withLock { $0.seen } }
        var wasCancelled: Bool { log.withLock { $0.cancelled } }

        func read(_ input: LabelReaderInput) async throws -> LabelReading {
            try await reading(input, event: "read")
        }

        func preparation(language: ScanLanguage, prewarm: Bool) -> (any LabelReadPreparation)? {
            guard preparing else { return nil }
            log.withLock { $0.events.append(prewarm ? "prewarm" : "prepare") }
            return Preparation(reader: self)
        }

        fileprivate func record(_ event: String) {
            log.withLock { $0.events.append(event) }
        }

        fileprivate func reading(_ input: LabelReaderInput, event: String) async throws -> LabelReading {
            log.withLock {
                $0.events.append("\(event) \(Seen(input))")
                $0.seen.append(Seen(input))
            }
            await gate?.wait()
            if Task.isCancelled {
                log.withLock { $0.cancelled = true }
                throw CancellationError()
            }
            return LabelReading(scanned: LabelScannerTests.cannedLabel, strategy: .guidedWithImages)
        }

        struct Preparation: LabelReadPreparation {
            let reader: Reader

            func plan(for input: LabelReaderInput) async -> PlannedPrompt {
                reader.record("plan \(Seen(input))")
                return PlannedPrompt(plan: .textOnly, front: input.front, panel: input.panel)
            }

            func read(_ input: LabelReaderInput, planned: PlannedPrompt) async throws -> LabelReading {
                #expect(planned.front?.image.width == input.front?.image.width && planned.panel?.image.width == input.panel?.image.width,
                        "The plan is for other photos")
                return try await reader.reading(input, event: "read planned")
            }
        }
    }

    static func photo(width: Int) -> LabelPhoto {
        let context = CGContext(
            data: nil, width: width, height: 8, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        return LabelPhoto(context.makeImage()!)
    }

    static func scanner(_ reader: Reader, _ pages: Pages) -> LabelScanner {
        LabelScanner(models: [ScanModel(tier: .onDevice, availability: .available, reader: reader)], pageReader: pages)
    }

    /// Waits until `condition` holds, for work running in other tasks.
    static func eventually(_ condition: () -> Bool) async {
        for _ in 0..<2_000 where !condition() {
            try? await Task.sleep(for: .milliseconds(2))
        }
    }

    @Test func aPreparedScanGivesTheSameOutcomeAsADirectOne() async {
        let front = Self.photo(width: 10), panel = Self.photo(width: 20)
        let direct = Self.scanner(Reader(), Pages())
        let reader = Reader(preparing: true)
        let prepared = Self.scanner(reader, Pages())

        let scan = prepared.prepare()
        scan.update(front: front, panel: panel)
        let report = await prepared.scan(prepared: scan)
        guard case .draft(let preparedDraft, let tier, let strategy) = report.outcome,
              case .draft(let directDraft, tier, strategy) = await direct.scan(front: front, panel: panel) else {
            Issue.record("Expected the same kind of draft both ways")
            return
        }
        #expect(preparedDraft == directDraft)
        // Prewarmed when prepared; the budget ran once both photos were in,
        // and the model got its plan.
        #expect(reader.events == ["prewarm", "plan 10/20", "read planned 10/20"])
        #expect(reader.seen == [Seen(front: 10, panel: 20)])
        // The direct path runs the same stages, without prewarming.
        let staged = Reader(preparing: true)
        _ = await Self.scanner(staged, Pages()).scan(front: front, panel: panel)
        #expect(staged.events == ["prepare", "plan 10/20", "read planned 10/20"])
    }

    @Test func aReplacedPhotosReadingIsStoppedAndNeverUsed() async {
        let gate = Gate()
        let pages = Pages(gates: [10: gate])
        let reader = Reader(preparing: true)
        let scanner = Self.scanner(reader, pages)
        let scan = scanner.prepare()
        let panel = Self.photo(width: 20)
        scan.update(front: Self.photo(width: 10), panel: panel)
        await Self.eventually { pages.started.contains(10) }

        // Retaken before its OCR finished.
        scan.update(front: Self.photo(width: 30), panel: panel)
        await Self.eventually { pages.cancelled.contains(10) }
        #expect(pages.cancelled == [10])
        gate.open()

        _ = await scanner.scan(prepared: scan)
        #expect(reader.seen == [Seen(front: 30, panel: 20)])
        // The panel was read once; the budget redone for the new front.
        #expect(pages.started.filter { $0 == 20 }.count == 1)
        // The budget for the old front never got its stopped reading.
        #expect(reader.events == ["prewarm", "plan 30/20", "read planned 30/20"])
    }

    @Test func aRemovedPhotoIsLeftOutAndAReadPhotoIsntReadAgain() async {
        let pages = Pages()
        let reader = Reader(preparing: true)
        let scanner = Self.scanner(reader, pages)
        let scan = scanner.prepare()
        let front = Self.photo(width: 10)
        scan.update(front: front, panel: Self.photo(width: 20))
        await scan.waitForEarlyWork()
        scan.update(front: front, panel: nil)

        _ = await scanner.scan(prepared: scan)
        #expect(reader.seen == [Seen(front: 10, panel: nil)])
        #expect(pages.started.sorted() == [10, 20])
        // With one photo, the budget runs at Read Label.
        #expect(reader.events == ["prewarm", "plan 10/20", "plan 10/-", "read planned 10/-"])
    }

    @Test func swappingMovesEachReadingWithItsPhotoAndRedoesTheBudget() async {
        let pages = Pages()
        let reader = Reader(preparing: true)
        let scanner = Self.scanner(reader, pages)
        let scan = scanner.prepare()
        let a = Self.photo(width: 10), b = Self.photo(width: 20)
        scan.update(front: a, panel: b)
        await scan.waitForEarlyWork()
        scan.update(front: b, panel: a)

        _ = await scanner.scan(prepared: scan)
        #expect(reader.seen == [Seen(front: 20, panel: 10)])
        #expect(pages.started.sorted() == [10, 20])
        #expect(reader.events == ["prewarm", "plan 10/20", "plan 20/10", "read planned 20/10"])
    }

    @Test func readLabelBeforeOCRFinishesWaitsForIt() async {
        let gate = Gate()
        let pages = Pages(gates: [20: gate])
        let reader = Reader()
        let scanner = Self.scanner(reader, pages)
        let scan = scanner.prepare()
        scan.update(front: nil, panel: Self.photo(width: 20))

        let reading = Task { await scanner.scan(prepared: scan) }
        try? await Task.sleep(for: .milliseconds(50))
        #expect(reader.seen.isEmpty)
        gate.open()
        guard case .draft = await reading.value.outcome else {
            Issue.record("Expected a draft")
            return
        }
        #expect(reader.seen == [Seen(front: nil, panel: 20)])
    }

    @Test func cancellingReadLabelStopsOCRAndTheModelGetsNothing() async {
        let gate = Gate()
        let pages = Pages(gates: [20: gate])
        let reader = Reader()
        let scanner = Self.scanner(reader, pages)
        let scan = scanner.prepare()
        scan.update(front: nil, panel: Self.photo(width: 20))
        await Self.eventually { pages.started.contains(20) }

        // Closing the review sheet cancels its task.
        let reading = Task { await scanner.scan(prepared: scan) }
        try? await Task.sleep(for: .milliseconds(20))
        reading.cancel()
        guard case .failed = await reading.value.outcome else {
            Issue.record("Expected a cancelled scan to fail")
            return
        }
        #expect(pages.cancelled == [20])
        #expect(reader.seen.isEmpty)
    }

    @Test func cancellingDuringTheModelStopsIt() async {
        let gate = Gate()
        let reader = Reader(gate: gate)
        let scanner = Self.scanner(reader, Pages())
        let scan = scanner.prepare()
        scan.update(front: Self.photo(width: 10), panel: Self.photo(width: 20))

        let reading = Task { await scanner.scan(prepared: scan) }
        await Self.eventually { !reader.seen.isEmpty }
        reading.cancel()
        guard case .failed = await reading.value.outcome else {
            Issue.record("Expected a cancelled scan to fail")
            return
        }
        #expect(reader.wasCancelled)
    }

    @Test func cancellingOrReleasingTheSheetsScanStopsItsWork() async {
        let gate = Gate()
        let pages = Pages(gates: [10: gate, 20: gate])
        let scanner = Self.scanner(Reader(), pages)
        let scan = scanner.prepare()
        scan.update(front: Self.photo(width: 10), panel: nil)
        await Self.eventually { pages.started.contains(10) }
        scan.cancel()
        await Self.eventually { pages.cancelled.contains(10) }
        #expect(pages.cancelled == [10])

        // Dismissing the sheet releases it.
        var released: PreparedLabelScan? = scanner.prepare()
        released?.update(front: nil, panel: Self.photo(width: 20))
        await Self.eventually { pages.started.contains(20) }
        released = nil
        await Self.eventually { pages.cancelled.contains(20) }
        #expect(pages.cancelled == [10, 20])
    }

    /// The app makes a new scanner at Read Label, as before plan 56, so a
    /// model that finished downloading while the sheet was open reads the
    /// label, and one still unavailable says why.
    @Test func readLabelUsesTheModelsAvailableThen() async {
        let pages = Pages()
        let reader = Reader(preparing: true)
        func scanner(_ availability: ModelAvailability) -> LabelScanner {
            LabelScanner(models: [ScanModel(tier: .onDevice, availability: availability, reader: reader)], pageReader: pages)
        }
        let notReady = scanner(.unavailable(.modelNotReady))
        let scan = notReady.prepare()
        scan.update(front: Self.photo(width: 10), panel: Self.photo(width: 20))
        guard case .unavailable(.modelNotReady) = await notReady.scan(prepared: scan).outcome else {
            Issue.record("Expected unavailable")
            return
        }
        // Not prepared, so no prewarm or budget; read as before.
        #expect(reader.events.isEmpty)
        guard case .draft = await scanner(.available).scan(prepared: scan).outcome else {
            Issue.record("Expected the model that became available to read the label")
            return
        }
        #expect(reader.events == ["read 10/20"])
        #expect(pages.started.sorted() == [10, 20])
        guard case .failed = await notReady.scan(prepared: notReady.prepare()).outcome else {
            Issue.record("Expected no photos to fail")
            return
        }
    }

    /// The Foundation Models reader's prewarmed session has the
    /// instructions its reads use, in the scan's language.
    @Test func thePreparedSessionHasTheReadersInstructions() throws {
        typealias Reader = FoundationModelLabelReader<SystemLanguageModel>
        let reader = Reader(model: .default, contextSize: 4_096, tokenCount: nil)
        let french = ScanLanguage(identifier: "fr-CA")
        let preparation = try #require(reader.preparation(language: french, prewarm: false) as? Reader.Preparation)
        #expect(preparation.language == french)
        #expect(preparation.instructions == Reader.instructions(for: french))
    }
}

/// The prompt-budget step picks the plan it always did, scaling each
/// photo once per size however many candidates it counts.
struct PlannedPromptTests {
    static func photo(_ width: Int, _ height: Int) -> LabelPhoto {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        return LabelPhoto(context.makeImage()!)
    }

    @Test func eachSizeIsScaledOnceAndTheChosenPlanKeepsItsImages() async {
        let input = LabelReaderInput(front: Self.photo(2_000, 1_500), panel: Self.photo(1_200, 1_600))
        let candidates = PromptBudget.candidates(hasFront: true, hasPanel: true, panelHasTable: false)
        // Only the panel at 768 fits: every candidate before it is counted.
        func cost(_ plan: PromptPlan) -> Int {
            plan == PromptPlan(includeFront: false, includePanel: true, maxImageSide: 768) ? 1_000 : 9_000
        }
        let expected = await PromptBudget.choose(from: candidates, contextSize: 4_096) { cost($0) }

        var scaled: [Int] = []
        var counted: [PromptPlan] = []
        let planned = await PromptBudget.plan(
            for: input, contextSize: 4_096,
            scale: { image, side in
                scaled.append(side)
                return LabelImage.downscaled(image, longestSide: side)
            },
            tokenCount: { planned in
                counted.append(planned.plan)
                // The images match the plan being counted.
                let side = planned.plan.maxImageSide
                #expect([planned.front, planned.panel].compactMap { $0 }.allSatisfy { side == nil || max($0.image.width, $0.image.height) == side })
                return cost(planned.plan)
            }
        )
        #expect(planned.plan == expected)
        #expect(counted == Array(candidates.prefix(6)))
        // Front and panel at 1024 and 768: four scalings, not eight.
        #expect(scaled.sorted() == [768, 768, 1024, 1024])
        #expect(planned.front == nil)
        #expect(planned.panel.map { max($0.image.width, $0.image.height) } == 768)
    }

    @Test func withoutCountingTheBestPlanIsSentAsIs() async {
        let front = Self.photo(2_000, 1_500)
        let planned = await PromptBudget.plan(for: LabelReaderInput(front: front, panel: nil), contextSize: 4_096, tokenCount: nil)
        #expect(planned.plan == PromptPlan(includeFront: true, includePanel: false, maxImageSide: nil))
        #expect(planned.front?.image === front.image)
    }
}
