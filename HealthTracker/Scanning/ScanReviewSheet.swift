import HealthCore
import HealthStore
import LabelScanning
import SwiftData
import SwiftUI

/// Reads the label in `photos`, then shows the food form pre-filled for
/// review. Nothing is saved until the user taps Save, which keeps a
/// thumbnail of the front photo on the new food. If the library already
/// has the product, the form offers it instead (Use Existing), or updates
/// it from the scan (Update Existing).
struct ScanReviewSheet: View {
    let photos: ScanPhotos
    /// The scan Scan Food started on its photo step, with any early work on
    /// these photos. Closing the sheet cancels it.
    let preparedScan: PreparedLabelScan
    /// The barcode Scan Food scanned before the photos, if any. Without one
    /// (No Barcode), the photos are checked for one while the label is read. It
    /// goes on the draft, so the new food keeps it, unless another food has
    /// it: Possible Duplicate offers that food first, and a new food is
    /// saved without the barcode.
    var barcode: GTIN?
    /// The presenting window's undo manager (see `ScanFoodSheet`).
    let undoManager: UndoManager?
    /// Called with the food the review ends with: the new one, or an
    /// existing one the user chose or updated instead.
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
                    // Closing throws away the label reading and photos.
                    startsDirty: true,
                    discardTitle: Self.discardTitle,
                    discardMessage: Self.discardMessage
                ) { draft in
                    let food = draft.makeFood()
                    food.thumbnailData = thumbnail(of: review)
                    food.panelPhotoData = panelPhoto(of: review)
                    modelContext.edit(undoManager: undoManager) {
                        modelContext.insert(food)
                        keepBarcode(of: draft, on: food)
                    }
                    onChoose?(food)
                }
            } else {
                NavigationStack {
                    ProgressView("Reading the label…")
                        .accessibilityIdentifier("scan-progress")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                CancelButton()
                            }
                        }
                }
                // Closing cancels the reading; the photos were just taken.
                .guardsUnsavedChanges(true, title: Self.discardTitle, message: String(localized: "The photos will be lost."))
                #if os(macOS)
                .frame(minWidth: 460, minHeight: 300)
                #endif
            }
        }
        .task {
            guard review == nil else { return }
            // Closing the sheet cancels this task, and with it the scan.
            // Barcode detection is quick beside the model, so it runs
            // alongside the read rather than after it.
            let photoBarcode = barcode == nil ? Task { await BarcodeReader.gtin(in: photos) } : nil
            var review = await LabelScanService.review(of: photos, prepared: preparedScan)
            let found = await photoBarcode?.value
            if let gtin = barcode ?? found {
                review.draft.barcode = gtin.digits
            }
            self.review = review
        }
    }

    private static var discardTitle: String { String(localized: "Discard this scan?") }
    private static var discardMessage: String { String(localized: "The label reading and photos will be lost.") }

    /// The draft's barcode goes on the food unless another food has it
    /// (`BarcodeFoodStore.keep`), so scanning the product finds one food.
    private func keepBarcode(of draft: FoodDraft, on food: Food) {
        if let gtin = draft.barcode.flatMap({ GTIN($0) }) {
            BarcodeFoodStore.keep(gtin, on: food, in: modelContext)
        }
    }

    /// A 1024 px JPEG of the front is kept on the food, and of the nutrition
    /// panel beside it.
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
                // The scan's photos and draft are dropped with the sheet.
                // The food takes the reviewed draft's barcode, as a queued
                // scan's would, unless the user removed it.
                if food.barcode == nil, draft.barcode != nil {
                    modelContext.edit(undoManager: undoManager) {
                        keepBarcode(of: draft, on: food)
                    }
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
                    // Starring the scan stars the food; an unstarred scan
                    // doesn't unstar it.
                    if draft.isFavorite {
                        food.isFavorite = true
                    }
                    keepBarcode(of: draft, on: food)
                }
                onChoose?(food)
            }
        )
    }
}
