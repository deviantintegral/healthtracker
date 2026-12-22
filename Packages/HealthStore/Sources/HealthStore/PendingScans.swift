import Foundation
import HealthCore
import SwiftData

// Writing pending label scans. A scan is queued with its photos, run on the
// device that took them (`begin`, `finish`), and then reviewed by the user
// on any device: a draft becomes a food only when the user saves it, and a
// correction changes its food only when the user applies it, through
// `Food.replaceLabel`. Reviewing either deletes the scan and its photos.
// Wrap each step the user takes in `ModelContext.edit(undoManager:_:)`, so
// one Undo brings the scan back.

extension PendingScan {
    /// Every pending scan, newest first.
    public static var newestFirst: FetchDescriptor<PendingScan> {
        FetchDescriptor<PendingScan>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
    }

    /// Queues a scan of `front` and `panel` (JPEGs) to run on this device.
    ///
    /// - Parameters:
    ///   - deviceID: this installation's identifier.
    ///   - barcode: the scanned barcode's GTIN, if any.
    ///   - food: for a correction, the food the scan checks.
    @discardableResult
    public static func queue(
        deviceID: String,
        barcode: GTIN?,
        food: Food? = nil,
        frontPhotoData: Data?,
        panelPhotoData: Data?,
        in context: ModelContext
    ) -> PendingScan {
        let scan = PendingScan(
            deviceID: deviceID,
            barcode: barcode?.digits,
            food: food,
            frontPhotoData: frontPhotoData,
            panelPhotoData: panelPhotoData
        )
        context.insert(scan)
        return scan
    }

    /// The scanned barcode.
    public var gtin: GTIN? { barcode.flatMap { GTIN($0) } }

    /// Whether this device runs the scan.
    public func runs(on deviceID: String) -> Bool { self.deviceID == deviceID }

    /// Marks the scan as running.
    public func begin() {
        state = .scanning
        modifiedAt = .now
    }

    /// Stores the scan's result. A failed scan can be scanned again; any
    /// other result waits for review.
    ///
    /// - Parameter photoBarcode: a barcode found in the photos (HealthCore's
    ///   `ScanBarcodes.choose`). It's kept only when the scan has no barcode
    ///   and isn't a correction, so the reviewed food can be saved with it.
    public func finish(with result: PendingScanResult, photoBarcode: GTIN? = nil) {
        self.result = result
        if barcode == nil, !isCorrection, let photoBarcode {
            barcode = photoBarcode.digits
        }
        if case .failed = result {
            state = .failed
        } else {
            state = .ready
        }
        modifiedAt = .now
    }

    /// Queues the scan again on `deviceID`, for a scan that failed or whose
    /// device never finished it. The photos must have synced.
    public func rescan(on deviceID: String) {
        self.deviceID = deviceID
        result = nil
        state = .waiting
        modifiedAt = .now
    }

    /// Whether the photos are here to scan (they sync as separate assets).
    public var hasPhotos: Bool { frontPhotoData != nil || panelPhotoData != nil }

    /// The scanned label, once read.
    public var draft: LabelDraft? {
        if case .draft(let draft) = result { return draft }
        return nil
    }

    /// What the scan would change on its food, or `nil` when it isn't a
    /// correction or hasn't been read.
    public var correction: LabelCorrection? {
        guard isCorrection, let food, let label = draft?.label, let basis = label.basis else { return nil }
        let scanned = FoodMatchDescription(name: label.name, brand: label.brand, labelBasis: basis, servingSizes: label.servingSizes, nutrients: label.nutrients)
        return LabelCorrection.compare(food: food.matchDescription, scanned: scanned)
    }

    /// Applies a correction the user chose, as HealthCore's
    /// `LabelCorrection.applying(_:to:)` describes: the food takes the
    /// scanned basis and the nutrients the scan read, keeps every other
    /// nutrient (converted to the new basis) and its serving sizes (such as
    /// the package size from bundled data), and gains the label's new
    /// ones. It goes through `Food.replaceLabel`, so its recipes are
    /// recalculated, then deletes the scan and its photos. Logged entries
    /// keep their snapshots.
    ///
    /// - Returns: the corrected food, or `nil` when the scan has no food,
    ///   no readable label, or can't be applied without losing nutrients it
    ///   didn't read; nothing changes then.
    @MainActor
    @discardableResult
    public func applyCorrection(thumbnailData: Data?, panelPhotoData: Data? = nil, in context: ModelContext) -> Food? {
        guard let food, let applied = correction?.applied else { return nil }
        food.replaceLabel(
            basis: applied.basis, servingSizes: applied.servingSizes, nutrients: applied.nutrients,
            thumbnailData: thumbnailData, panelPhotoData: panelPhotoData
        )
        if food.barcode == nil {
            food.barcode = barcode
        }
        context.delete(self)
        return food
    }

    /// Finishes a draft with the food the user ended with: the new food
    /// they saved, or an existing one they used or updated instead. The
    /// food takes `barcode` as `BarcodeFoodStore.keep` allows (it has none,
    /// and no other food has this one), so scanning the product again finds
    /// one food. `barcode` is the review's, which the user may have
    /// corrected or removed, so not always the scan's own. The scan and its
    /// photos are deleted.
    @MainActor
    public func resolve(with food: Food, barcode: GTIN?, in context: ModelContext) {
        if let barcode {
            BarcodeFoodStore.keep(barcode, on: food, in: context)
        }
        context.delete(self)
    }

    /// Drops a ready correction whose scan agrees with its food
    /// (`LabelCorrection.clearsByItself`), as there is nothing to review.
    /// A correction that differs, can't be compared, isn't ready, has lost
    /// its food or label, or a new food's draft is left alone. It doesn't
    /// save.
    ///
    /// - Returns: whether the scan was deleted.
    @discardableResult
    public func clearIfLabelMatches(in context: ModelContext) -> Bool {
        guard isCorrection, state == .ready, correction?.clearsByItself == true else { return false }
        context.delete(self)
        return true
    }

    /// Drops the scan and its photos without changing any food.
    public func dismiss(in context: ModelContext) {
        context.delete(self)
    }
}
