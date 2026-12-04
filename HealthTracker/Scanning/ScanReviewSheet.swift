import HealthStore
import LabelScanning
import SwiftData
import SwiftUI

/// Reads the label in `photos`, then shows the food form pre-filled for
/// review. Nothing is saved until the user taps Save, which keeps a
/// thumbnail of the front photo on the new food.
struct ScanReviewSheet: View {
    let photos: ScanPhotos
    /// Called with the new food after it's inserted.
    var onSave: ((Food) -> Void)?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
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
                    notice: review.notice
                ) { draft in
                    let food = draft.makeFood()
                    // Only a small JPEG of the front is kept; the panel photo
                    // is dropped with the sheet.
                    food.thumbnailData = review.photos.front.flatMap { LabelImage.thumbnailJPEG(from: $0) }
                    modelContext.edit(undoManager: undoManager) {
                        modelContext.insert(food)
                    }
                    onSave?(food)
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
            review = await LabelScanService.review(of: photos)
        }
    }
}
