import Foundation
import HealthCore
import Synchronization

/// A label scan started before Read Label (plan 56). Scan Label makes one
/// when it opens, with `LabelScanner.prepare()`, which prewarms the
/// on-device model. Each photo's OCR starts as soon as it's in a slot, and
/// the prompt budget as soon as both slots are full. At Read Label,
/// `LabelScanner.scan(prepared:)` waits for whatever isn't finished and
/// reads the label: the same prompt and outcome as `scan(front:panel:)`.
///
/// HealthCore's `EarlyScanWork` decides what's stale: OCR follows its
/// photo (Swap moves it, replacing or removing the photo stops it), and the
/// prompt budget is redone whenever a slot changes. Work that was cancelled
/// never reaches the model.
///
/// `cancel()`, or releasing the scan, stops its work. Safe to use from any
/// thread.
public final class PreparedLabelScan: Sendable {
    /// When the scan was prepared, for `ScanTiming.beforeReadLabel`.
    let preparedAt = ContinuousClock.now
    /// Each available model's preparation, by tier.
    let preparations: [ModelTier: any LabelReadPreparation]
    private let pageReader: any PageReading
    private let language: ScanLanguage
    private let signposts: ScanSignposts
    /// Whether any model can run. When none can, no work starts: the scan
    /// says why at Read Label.
    private let canRead: Bool
    private let state = Mutex(State())

    private struct State {
        var work = EarlyScanWork<ObjectIdentifier>()
        /// The photos in the slots, by identity.
        var photos: [ObjectIdentifier: LabelPhoto] = [:]
        /// Each photo's OCR.
        var reads: [ObjectIdentifier: Task<PageRead, Never>] = [:]
        /// The input for the photos in the slots, with the prompt budget.
        var early: Task<EarlyResult, Never>?
    }

    init(scanner: LabelScanner, prewarm: Bool) {
        pageReader = scanner.pageReader
        language = scanner.language
        signposts = scanner.signposts
        var preparations: [ModelTier: any LabelReadPreparation] = [:]
        if case .success(let tiers) = scanner.tiers {
            for tier in tiers {
                // Only the on-device model is prewarmed (plan 56).
                if let model = scanner.models.first(where: { $0.tier == tier }),
                   let preparation = model.reader.preparation(language: scanner.language, prewarm: prewarm && tier == .onDevice) {
                    preparations[tier] = preparation
                }
            }
            canRead = true
        } else {
            canRead = false
        }
        self.preparations = preparations
    }

    deinit {
        cancel()
    }

    /// The slots now hold these photos. Call it whenever a photo is added,
    /// replaced, removed or swapped; photos that didn't change keep their
    /// work.
    public func update(front: LabelPhoto?, panel: LabelPhoto?) {
        state.withLock { state in
            for photo in [front, panel].compactMap({ $0 }) {
                state.photos[ObjectIdentifier(photo.image)] = state.photos[ObjectIdentifier(photo.image)] ?? photo
            }
            let changes = state.work.update(ScanSlots(
                front: front.map { ObjectIdentifier($0.image) },
                panel: panel.map { ObjectIdentifier($0.image) }
            ))
            apply(changes, to: &state)
        }
    }

    /// Stops all work and empties the slots.
    public func cancel() {
        state.withLock { state in
            apply(state.work.cancel(), to: &state)
            state.photos = [:]
        }
    }

    /// Waits for the early work on the photos in the slots, starting the
    /// prompt budget if only one slot is full. For the evaluation, which
    /// measures Read Label after the early work, as when the user takes
    /// their time over the photos.
    public func waitForEarlyWork() async {
        _ = await readLabel().early?.value
    }

    /// Read Label: the photos in the slots, and their early work (started
    /// now if it hadn't). Nil work when no model can read.
    func readLabel() -> (photos: ScanSlots<LabelPhoto>, early: Task<EarlyResult, Never>?) {
        state.withLock { state in
            apply(state.work.readLabel(), to: &state)
            let photos = ScanSlots(
                front: state.work.slots.front.flatMap { state.photos[$0] },
                panel: state.work.slots.panel.flatMap { state.photos[$0] }
            )
            return (photos, state.early)
        }
    }

    private func apply(_ changes: EarlyScanWork<ObjectIdentifier>.Changes, to state: inout State) {
        for id in changes.stopReading {
            state.reads.removeValue(forKey: id)?.cancel()
            state.photos[id] = nil
        }
        if changes.dropBudget {
            state.early?.cancel()
            state.early = nil
        }
        guard canRead else { return }
        for id in changes.startReading {
            guard let photo = state.photos[id] else { continue }
            state.reads[id] = read(photo)
        }
        if let slots = changes.startBudget {
            let front = slots.front.flatMap { id in state.photos[id].map { ($0, state.reads[id]) } }
            let panel = slots.panel.flatMap { id in state.photos[id].map { ($0, state.reads[id]) } }
            state.early = prepareInput(front: front, panel: panel)
        }
    }

    /// One photo's OCR. Failures leave the text empty; the model still gets
    /// the photo.
    private func read(_ photo: LabelPhoto) -> Task<PageRead, Never> {
        let pageReader = pageReader
        let signposts = signposts
        return Task {
            let clock = ContinuousClock()
            let start = clock.now
            let interval = signposts.begin("OCR")
            let page = (try? await pageReader.read(photo.image)) ?? RecognizedPage()
            signposts.end("OCR", interval)
            return PageRead(page: page, duration: clock.now - start, cancelled: Task.isCancelled)
        }
    }

    /// Waits for the photos' OCR, then runs each model's prompt budget.
    private func prepareInput(
        front: (LabelPhoto, Task<PageRead, Never>?)?,
        panel: (LabelPhoto, Task<PageRead, Never>?)?
    ) -> Task<EarlyResult, Never> {
        let language = language
        let preparations = preparations
        let signposts = signposts
        return Task {
            let frontRead = await front?.1?.value
            let panelRead = await panel?.1?.value
            var result = EarlyResult(
                input: LabelReaderInput(
                    front: front?.0, panel: panel?.0,
                    frontText: frontRead?.page ?? RecognizedPage(), panelText: panelRead?.page ?? RecognizedPage(),
                    language: language
                ),
                frontOCR: frontRead?.duration,
                panelOCR: panelRead?.duration,
                cancelled: frontRead?.cancelled == true || panelRead?.cancelled == true
            )
            guard !result.cancelled, !Task.isCancelled, !preparations.isEmpty else {
                result.cancelled = result.cancelled || Task.isCancelled
                return result
            }
            let clock = ContinuousClock()
            let start = clock.now
            let interval = signposts.begin("Prompt budget")
            for (tier, preparation) in preparations {
                result.plans[tier] = await preparation.plan(for: result.input)
            }
            signposts.end("Prompt budget", interval)
            result.promptBudget = clock.now - start
            // A budget counted while cancelled may have given up early.
            result.cancelled = Task.isCancelled
            return result
        }
    }
}

/// One photo's OCR result.
struct PageRead: Sendable {
    var page: RecognizedPage
    var duration: Duration
    /// Cancelled work may be incomplete, so it's never used.
    var cancelled: Bool
}

/// The early work for the photos in the slots: the model's input, and the
/// prompt each model will be sent.
struct EarlyResult: Sendable {
    var input: LabelReaderInput
    var plans: [ModelTier: PlannedPrompt] = [:]
    var frontOCR: Duration?
    var panelOCR: Duration?
    var promptBudget: Duration?
    /// Some of it was cancelled, so the model mustn't get it.
    var cancelled: Bool
}
