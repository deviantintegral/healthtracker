import HealthCore
import HealthStore
import LabelScanning
import SwiftData
import SwiftUI

/// The To Review section at the top of Foods: label scans running in the
/// background, and finished ones waiting for the user. Pending scans sync,
/// so a scan taken on the iPhone can be reviewed on the Mac.
struct PendingScansSection<Row: View>: View {
    let scans: [PendingScan]
    /// Swipe to delete dismisses scans.
    let onDismiss: ([PendingScan]) -> Void
    @ViewBuilder let row: (PendingScan) -> Row

    var body: some View {
        if !scans.isEmpty {
            Section {
                ForEach(scans) { scan in
                    row(scan)
                }
                .onDelete { offsets in
                    onDismiss(offsets.map { scans[$0] })
                }
            } header: {
                Text("To Review (\(scans.count))")
                    .accessibilityIdentifier("pending-scans-header")
            }
        }
    }
}

/// One pending scan: its photo, what it is, and where it's up to.
struct PendingScanRow: View {
    let scan: PendingScan

    var body: some View {
        AdaptiveRow(spacing: 10) {
            if let photo = scan.frontPhotoData ?? scan.panelPhotoData {
                FoodThumbnail(data: photo, name: title, identifierPrefix: "pending-scan-thumbnail")
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                AdaptiveRow(spacing: 4) {
                    if status.isWorking {
                        ProgressView()
                            .controlSize(.mini)
                    }
                    // Orange alone is under 3:1 on white, so the text is
                    // secondary and the triangle, which the text repeats
                    // for VoiceOver, carries the colour.
                    if status.isAttention {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .accessibilityHidden(true)
                    }
                    Text(status.text)
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("pending-scan-\(title)")
    }

    private var title: String { PendingScanStatus.title(of: scan) }
    private var status: PendingScanStatus { PendingScanStatus(scan) }
}

/// Where a pending scan is up to, as its row says it.
struct PendingScanStatus {
    var text: String
    /// A scan is running on this device.
    var isWorking = false
    /// It needs the user: failed, or found differences.
    var isAttention = false
    /// It can be read again here: it failed, or another device never
    /// finished it, and its photos have synced.
    var canRescan = false
    /// Its review can be opened.
    var canReview = false

    @MainActor
    init(_ scan: PendingScan) {
        let mine = scan.runs(on: ScanDevice.id)
        let canRead = scan.hasPhotos && LabelScanService.unavailableReason == nil
        switch scan.state {
        case .waiting, .scanning:
            if mine {
                text = String(localized: "Reading the label…")
                isWorking = true
            } else {
                text = String(localized: "Scanning on another device")
                canRescan = canRead
            }
            // The photos can be filled in by hand meanwhile.
            canReview = !scan.isCorrection && scan.hasPhotos
        case .failed:
            text = String(localized: "The label couldn’t be read")
            isAttention = true
            canRescan = canRead
            canReview = !scan.isCorrection
        case .ready:
            canReview = true
            if scan.isCorrection {
                if let correction = scan.correction {
                    let count = correction.nutrients.count + correction.newServings.count
                    text = if correction.isEmpty {
                        String(localized: "The label matches")
                    } else if count == 0 || !correction.canApply {
                        // Incomparable: the label has no weight or volume.
                        String(localized: "Check the label")
                    } else if count == 1 {
                        String(localized: "1 difference to check")
                    } else {
                        String(localized: "\(count) differences to check")
                    }
                    isAttention = !correction.isEmpty
                } else if scan.food == nil {
                    text = String(localized: "Waiting for the food to sync")
                    canReview = false
                } else {
                    text = String(localized: "The label couldn’t be read")
                    isAttention = true
                    canRescan = canRead
                }
            } else if scan.draft != nil {
                text = String(localized: "New food, ready to check")
                isAttention = true
            } else {
                text = String(localized: "Fill in from the photos")
                isAttention = true
            }
        }
    }

    /// "Label check: " and the food's name for a correction, so it isn't
    /// mistaken for the food; else what the scan read, or a placeholder.
    @MainActor
    static func title(of scan: PendingScan) -> String {
        if scan.isCorrection, let food = scan.food { return String(localized: "Label check: \(food.name)") }
        if let name = scan.draft?.label.name, !name.isEmpty { return name }
        if let gtin = scan.gtin { return String(localized: "Barcode \(gtin.displayCode)") }
        return String(localized: "Scanned Label")
    }
}

/// Reviewing a finished scan: a correction for an existing food, or a new
/// food's draft.
struct PendingScanReview: View {
    let scan: PendingScan
    /// The presenting window's undo manager, which records the review.
    let undoManager: UndoManager?
    /// Called with the food the review ends with.
    var onChoose: ((Food) -> Void)?
    /// Called after a scanned label was applied to its food, with the Undo
    /// banner to offer (iOS).
    var onApplyLabel: ((Food, UndoOffer?) -> Void)?
    /// Called after the review's Dismiss dismissed the scan, with the Undo
    /// banner to offer (iOS).
    var onDismissScan: ((UndoOffer?) -> Void)?

    var body: some View {
        if scan.isCorrection {
            CorrectionReview(scan: scan, undoManager: undoManager, onApplyLabel: onApplyLabel, onDismissScan: onDismissScan)
        } else {
            PendingDraftReview(scan: scan, undoManager: undoManager, onChoose: onChoose)
        }
    }
}

/// A new food's draft from a background scan: the food form, pre-filled,
/// with Possible Duplicate. Saving keeps the scan's barcode on the food
/// and deletes the scan, in one undoable edit.
private struct PendingDraftReview: View {
    let scan: PendingScan
    let undoManager: UndoManager?
    var onChoose: ((Food) -> Void)?

    @Environment(\.modelContext) private var modelContext
    @State private var review: ScanReview?

    var body: some View {
        Group {
            if let review {
                FoodForm(
                    title: String(localized: "New Food"),
                    draft: review.draft,
                    flags: review.flags,
                    photos: review.photos,
                    notice: review.notice,
                    duplicateActions: duplicateActions(for: review),
                    // Closing keeps the scan in To Review, so only edits
                    // are lost.
                    discardTitle: String(localized: "Discard your changes?"),
                    discardMessage: String(localized: "The scan stays in To Review.")
                ) { draft in
                    let food = draft.makeFood()
                    food.thumbnailData = thumbnail(of: review)
                    food.panelPhotoData = panelPhoto(of: review)
                    modelContext.edit(undoManager: undoManager) {
                        modelContext.insert(food)
                        scan.resolve(with: food, barcode: draft.barcode.flatMap { GTIN($0) }, in: modelContext)
                    }
                    onChoose?(food)
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task {
            // Decoding the photos is the slow part; do it once.
            var review = LabelScanService.review(of: scan.result, photos: ScanPhotoData.photos(of: scan))
            review.draft.barcode = scan.barcode
            self.review = review
        }
    }

    private func thumbnail(of review: ScanReview) -> Data? {
        review.photos.front.flatMap { LabelImage.thumbnailJPEG(from: $0) }
    }

    private func panelPhoto(of review: ScanReview) -> Data? {
        review.photos.panel.flatMap { LabelImage.thumbnailJPEG(from: $0) }
    }

    private func duplicateActions(for review: ScanReview) -> DuplicateActions {
        DuplicateActions(
            replacesPhoto: review.photos.front != nil || review.photos.panel != nil,
            useExisting: { food, draft in
                modelContext.edit(undoManager: undoManager) {
                    scan.resolve(with: food, barcode: draft.barcode.flatMap { GTIN($0) }, in: modelContext)
                }
                onChoose?(food)
            },
            updateExisting: { food, draft in
                let photo = thumbnail(of: review)
                let panel = panelPhoto(of: review)
                modelContext.edit(undoManager: undoManager) {
                    food.replaceLabel(
                        basis: draft.labelBasis,
                        servingSizes: draft.namedServingSizes,
                        nutrients: draft.nutrients,
                        thumbnailData: photo,
                        panelPhotoData: panel
                    )
                    if draft.isFavorite {
                        food.isFavorite = true
                    }
                    scan.resolve(with: food, barcode: draft.barcode.flatMap { GTIN($0) }, in: modelContext)
                }
                onChoose?(food)
            }
        )
    }
}

/// A correction for a food saved from a product database: the food's
/// values beside the scanned label's, with two outcomes at the bottom:
/// Apply Scanned Label (all or nothing) and Keep Saved Values. Nothing
/// changes until the user applies it.
private struct CorrectionReview: View {
    let scan: PendingScan
    let undoManager: UndoManager?
    var onApplyLabel: ((Food, UndoOffer?) -> Void)?
    var onDismissScan: ((UndoOffer?) -> Void)?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @State private var photos: ScanPhotos?
    @State private var photosShown = false

    var body: some View {
        NavigationStack {
            Form {
                if let food = scan.food, let correction = scan.correction {
                    Section {
                        LabeledContent("Food", value: food.name)
                        if let brand = food.brand {
                            LabeledContent("Brand", value: brand)
                        }
                    } footer: {
                        // Differences speak for themselves, below.
                        if correction.isEmpty {
                            Text("The scanned label agrees with the saved values.")
                        }
                    }
                    if !correction.nutrients.isEmpty {
                        Section {
                            ForEach(correction.nutrients, id: \.nutrient) { difference in
                                differenceRow(difference)
                            }
                        } header: {
                            Text(comparedPer(correction))
                        } footer: {
                            if correction.nutrients.contains(where: \.isLargeChange) {
                                Text("A large change is more often a misread than a wrong entry. Check the photos before applying.")
                            }
                        }
                    }
                    if !correction.unread.isEmpty, !correction.isEmpty {
                        Section {
                            ForEach(correction.unread, id: \.nutrient) { kept in
                                keptRow(kept)
                            }
                        } header: {
                            Text(keptHeader(correction))
                        } footer: {
                            Text("The scan didn’t read these. Apply keeps the saved values.")
                        }
                    }
                    if !correction.newServings.isEmpty {
                        Section("New Serving Sizes") {
                            ForEach(correction.newServings, id: \.self) { serving in
                                Text(PortionText.withMeasure(serving))
                                    .accessibilityIdentifier("correction-serving-\(serving.name)")
                            }
                        }
                    }
                    if correction.isIncomparable {
                        Section {
                            // Only an incomparable label can't be applied.
                            Text(correction.applied == nil
                                ? "The label’s values couldn’t be compared, because its serving has no weight or volume, so Apply isn’t available. Check the photos and edit the food instead."
                                : "The label’s values couldn’t be compared, because its serving has no weight or volume. Check the photos.")
                                .foregroundStyle(.secondary)
                        }
                    }
                } else {
                    Section {
                        Text("This scan can’t be compared with the food.")
                            .foregroundStyle(.secondary)
                    }
                }
                #if os(iOS)
                outcomesSection
                #endif
            }
            .formStyle(.grouped)
            .accessibilityIdentifier("correction-form")
            #if os(macOS)
            // Pinned below the form on the Mac, where a sheet's rows run
            // past its height and the outcomes would sit out of sight.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    Divider()
                    HStack {
                        Spacer()
                        keepButton(fullWidth: false)
                        applyButton(fullWidth: false)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                }
                .background(.bar)
            }
            #endif
            .navigationTitle("Check Label")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .accessibilityIdentifier("correction-close")
                }
                if let photos, !photos.isEmpty {
                    ToolbarItem {
                        Button(photosShown ? "Hide Photos" : "Show Photos", systemImage: "photo.on.rectangle") {
                            photosShown.toggle()
                        }
                        .accessibilityIdentifier("correction-photos")
                    }
                }
            }
            .scanPhotos(photos, isPresented: $photosShown)
            // The toolbar's photos button sets `photosShown`; see
            // `observes(_:)`.
            .observes(photosShown)
        }
        .task {
            photos = ScanPhotoData.photos(of: scan)
        }
        #if os(macOS)
        .frame(
            minWidth: ScanPhotosView.sheetWidth(form: 440, showsPhotos: photosShown),
            idealWidth: ScanPhotosView.sheetWidth(form: 500, showsPhotos: photosShown),
            minHeight: 420, idealHeight: 560)
        #endif
    }

    /// The two outcomes. Apply is the default action and applies at once,
    /// as one undoable change: choosing it is the decision. Keep Saved
    /// Values isn't destructive (the food keeps its values) but does drop
    /// the scan, undoably. Full-width at the bottom of the form on iPhone
    /// and iPad; pinned below it on the Mac.
    private var outcomesSection: some View {
        Section {
            applyButton(fullWidth: true)
            keepButton(fullWidth: true)
        }
        .listRowBackground(Color.clear)
    }

    private func applyButton(fullWidth: Bool) -> some View {
        Button {
            apply()
        } label: {
            Text("Apply Scanned Label")
                .frame(maxWidth: fullWidth ? .infinity : nil)
        }
        .buttonStyle(.borderedProminent)
        .keyboardShortcut(.defaultAction)
        .disabled(!(scan.correction?.canApply ?? false))
        .accessibilityIdentifier("correction-apply")
    }

    private func keepButton(fullWidth: Bool) -> some View {
        Button {
            dismissScan()
        } label: {
            Text("Keep Saved Values")
                .frame(maxWidth: fullWidth ? .infinity : nil)
        }
        .buttonStyle(.bordered)
        .accessibilityIdentifier("correction-dismiss")
    }

    private func comparedPer(_ correction: LabelCorrection) -> String {
        switch correction.comparedPer {
        case .grams?: String(localized: "Per 100 g: Saved → Scanned")
        case .milliliters?: String(localized: "Per 100 ml: Saved → Scanned")
        default: String(localized: "Saved → Scanned")
        }
    }

    private func keptHeader(_ correction: LabelCorrection) -> String {
        switch correction.comparedPer {
        case .grams?: String(localized: "Per 100 g: Not Read, Kept")
        case .milliliters?: String(localized: "Per 100 ml: Not Read, Kept")
        default: String(localized: "Not Read, Kept")
        }
    }

    private func keptRow(_ kept: LabelCorrection.NutrientDifference) -> some View {
        LabeledContent {
            Text(verbatim: value(kept.current, kept.nutrient))
                .monospacedDigit()
        } label: {
            Text(kept.nutrient.name)
        }
        .accessibilityIdentifier("correction-kept-\(kept.nutrient.rawValue)")
    }

    private func differenceRow(_ difference: LabelCorrection.NutrientDifference) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            LabeledContent {
                Text(verbatim: "\(value(difference.current, difference.nutrient)) → \(value(difference.scanned, difference.nutrient))")
                    .monospacedDigit()
            } label: {
                Text(difference.nutrient.name)
            }
            if difference.isLargeChange {
                // An icon and words, never colour alone.
                Label {
                    Text("Check the photo")
                        .foregroundStyle(.secondary)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
                .stacksIconAtAccessibilitySizes()
                .font(.footnote)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(differenceDescription(difference))
        .accessibilityIdentifier("correction-\(difference.nutrient.rawValue)")
    }

    /// The row as one sentence for VoiceOver, such as "Energy: saved 600
    /// kcal, scanned 781 kcal. Check the photo."
    private func differenceDescription(_ difference: LabelCorrection.NutrientDifference) -> String {
        let name = difference.nutrient.name
        let scanned = value(difference.scanned, difference.nutrient)
        let sentence: String
        if difference.current == nil {
            sentence = String(localized: "\(name): not stated, scanned \(scanned)")
        } else {
            let saved = value(difference.current, difference.nutrient)
            sentence = String(localized: "\(name): saved \(saved), scanned \(scanned)")
        }
        return difference.isLargeChange
            ? String(localized: "\(sentence). Check the photo.")
            : sentence
    }

    private func value(_ amount: Double?, _ nutrient: Nutrient) -> String {
        guard let amount else { return "—" }
        return nutrient == .energy ? energyUnit.format(kilocalories: amount) : nutrient.format(amount)
    }

    private func apply() {
        let thumbnail = photos?.front.flatMap { LabelImage.thumbnailJPEG(from: $0) }
        let panel = photos?.panel.flatMap { LabelImage.thumbnailJPEG(from: $0) }
        let food = modelContext.edit(undoManager: undoManager) {
            scan.applyCorrection(thumbnailData: thumbnail, panelPhotoData: panel, in: modelContext)
        }
        if let food {
            let offer = UndoOffer.after(
                actionName: String(localized: "Apply Scanned Label"),
                message: String(localized: "Updated \(food.name)"),
                undoManager: undoManager,
                systemImage: "checkmark.circle.fill"
            )
            onApplyLabel?(food, offer)
        }
        dismiss()
    }

    private func dismissScan() {
        let offer = PendingScanActions.dismiss([scan], in: modelContext, undoManager: undoManager)
        onDismissScan?(offer)
        dismiss()
    }
}

/// Reading a scan again on this device, and dropping one.
@MainActor
enum PendingScanActions {
    static func rescan(_ scan: PendingScan, in context: ModelContext, undoManager: UndoManager?) {
        context.edit(undoManager: undoManager) {
            scan.rescan(on: ScanDevice.id)
        }
        PendingScanRunner.shared?.runWaitingScans()
    }

    /// Dismisses `scans` as one undoable change, and returns the Undo
    /// banner to offer (iOS).
    @discardableResult
    static func dismiss(_ scans: [PendingScan], in context: ModelContext, undoManager: UndoManager?) -> UndoOffer? {
        let live = scans.filter { !$0.isDeleted }
        guard !live.isEmpty else { return nil }
        context.edit(undoManager: undoManager) {
            for scan in live { scan.dismiss(in: context) }
        }
        return offer(dismissing: live.count, undoManager: undoManager)
    }

    /// Names the dismissal just made ("Dismiss Scan") and returns its Undo
    /// banner: "Dismissed Scan", or "Dismissed 2 Scans".
    static func offer(dismissing count: Int, undoManager: UndoManager?) -> UndoOffer? {
        guard count > 0 else { return nil }
        return UndoOffer.after(
            actionName: count == 1 ? String(localized: "Dismiss Scan") : String(localized: "Dismiss Scans"),
            message: count == 1 ? String(localized: "Dismissed Scan") : String(localized: "Dismissed \(count) Scans"),
            undoManager: undoManager
        )
    }
}

/// What Food > Review Scan acts on in the focused window: the first scan
/// ready for review.
struct ReviewScanAction {
    let review: () -> Void
}

/// What Food > Rescan acts on: the selected scans, when all of them can be
/// read again here.
struct RescanScansAction {
    let rescan: () -> Void
}

extension FocusedValues {
    @Entry var reviewScan: ReviewScanAction?
    @Entry var rescanScans: RescanScansAction?
}
