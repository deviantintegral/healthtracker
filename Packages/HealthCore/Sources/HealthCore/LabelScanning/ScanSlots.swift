/// One of a label scan's two photos.
public enum ScanSlot: String, CaseIterable, Sendable {
    /// The product's front, for its name and brand.
    case front
    /// The Nutrition Facts panel.
    case panel
}

/// Where photos that arrive without a slot (dropped, pasted or imported
/// from an iPhone) go.
public enum ScanPlacement: Equatable, Sendable {
    /// Into this slot, replacing what was there.
    case slot(ScanSlot)
    /// Replace both slots with the first two photos, assigned by guessing
    /// which one is the panel.
    case guess
}

/// The two photos of a label scan. Generic over the image type so the rules
/// are tested on Linux; the app uses `CGImage`.
///
/// A photo chosen with a slot's own button (Choose File…, Choose from
/// Photos…, Take Photo…) always replaces that slot. Photos that arrive
/// without a slot are placed by `placement(forAdding:)`.
public struct ScanSlots<Image> {
    public var front: Image?
    public var panel: Image?

    public init(front: Image? = nil, panel: Image? = nil) {
        self.front = front
        self.panel = panel
    }

    public var isEmpty: Bool { front == nil && panel == nil }

    public subscript(slot: ScanSlot) -> Image? {
        get { slot == .front ? front : panel }
        set {
            switch slot {
            case .front: front = newValue
            case .panel: panel = newValue
            }
        }
    }

    /// Swaps front and panel, for when a guess was wrong.
    public mutating func swap() {
        (front, panel) = (panel, front)
    }

    /// Fills the empty slots from `other`, without the photo a barcode was
    /// read from: only its barcode is kept, because a barcode is rarely on
    /// the product's front. A slot that already has a photo keeps it.
    public mutating func fill(from other: ScanSlots, except isBarcodePhoto: (Image) -> Bool) {
        for slot in ScanSlot.allCases where self[slot] == nil {
            if let photo = other[slot], !isBarcodePhoto(photo) { self[slot] = photo }
        }
    }

    /// Where `count` photos that arrive together without a slot go. Two or
    /// more, or any into an empty scan, are assigned by guessing which is
    /// the panel. One into a scan that already has a photo fills the empty
    /// slot, the panel first, and replaces the front when both are full.
    /// Nil when there are no photos.
    public func placement(forAdding count: Int) -> ScanPlacement? {
        guard count > 0 else { return nil }
        if isEmpty || count > 1 { return .guess }
        return panel == nil ? .slot(.panel) : .slot(.front)
    }
}

extension ScanSlots: Equatable where Image: Equatable {}
extension ScanSlots: Sendable where Image: Sendable {}
