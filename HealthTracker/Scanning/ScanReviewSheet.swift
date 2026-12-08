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
    /// The barcode Scan Food scanned before the photos, if any. It goes on
    /// the draft, so the new food keeps it.
    var barcode: GTIN?
    /// The presenting window's undo manager (see `ScanFoodSheet`).
    let undoManager: UndoManager?
    /// Called with the food the review ends with: the new one, or an
    /// existing one the user chose or updated instead.
    var onChoose: ((Food) -> Void)?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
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
                    duplicateActions: duplicateActions(for: review)
                ) { draft in
                    let food = draft.makeFood()
                    food.thumbnailData = thumbnail(of: review)
                    food.panelPhotoData = panelPhoto(of: review)
                    modelContext.edit(undoManager: undoManager) {
                        modelContext.insert(food)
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
                                Button("Cancel") { dismiss() }
                            }
                        }
                }
                #if os(macOS)
                .frame(minWidth: 460, minHeight: 300)
                #endif
            }
        }
        .task {
            guard review == nil else { return }
            // Closing the sheet cancels this task, and with it the scan.
            var review = await LabelScanService.review(of: photos, prepared: preparedScan)
            if let barcode {
                review.draft.barcode = barcode.digits
            }
            self.review = review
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
            useExisting: { food in
                // The scan's photos and draft are dropped with the sheet.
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
                }
                onChoose?(food)
            }
        )
    }
}
