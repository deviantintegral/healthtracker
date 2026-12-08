/// Which of a label scan's early work to keep, start and drop as photos
/// come and go in Scan Label (plan 56). LabelScanning's prepared scan runs
/// the work; this decides when it's stale. Generic over the photo's
/// identity, so it's tested on Linux.
///
/// OCR belongs to the photo: it starts when a photo arrives, follows it to
/// the other slot (Swap), and stops when the photo leaves both slots. The
/// prompt budget belongs to the slots, because it treats the front and the
/// panel differently: it starts when both slots are full, or at Read Label
/// with one photo, and any change to a slot makes it stale.
public struct EarlyScanWork<Photo: Hashable & Sendable>: Sendable {
    /// What to start and stop after a change.
    public struct Changes: Equatable, Sendable {
        /// Photos to read, front first.
        public var startReading: [Photo]
        /// Photos whose reading to stop: they left both slots.
        public var stopReading: Set<Photo>
        /// Whether the prompt budget started earlier is stale.
        public var dropBudget: Bool
        /// The slots to work out the prompt budget for.
        public var startBudget: ScanSlots<Photo>?

        public init(
            startReading: [Photo] = [], stopReading: Set<Photo> = [],
            dropBudget: Bool = false, startBudget: ScanSlots<Photo>? = nil
        ) {
            self.startReading = startReading
            self.stopReading = stopReading
            self.dropBudget = dropBudget
            self.startBudget = startBudget
        }
    }

    /// The photos in the slots.
    public private(set) var slots = ScanSlots<Photo>()
    /// Photos being read or read.
    public private(set) var reading: Set<Photo> = []
    /// The slots the current prompt budget is for, if one was started.
    public private(set) var budget: ScanSlots<Photo>?

    public init() {}

    /// The slots now hold `newSlots`.
    public mutating func update(_ newSlots: ScanSlots<Photo>) -> Changes {
        guard newSlots != slots else { return Changes() }
        var changes = Changes()
        let photos = [newSlots.front, newSlots.panel].compactMap { $0 }
        changes.stopReading = reading.subtracting(photos)
        for photo in photos where !reading.contains(photo) && !changes.startReading.contains(photo) {
            changes.startReading.append(photo)
        }
        reading = Set(photos)
        if budget != nil {
            changes.dropBudget = true
            budget = nil
        }
        slots = newSlots
        if newSlots.front != nil && newSlots.panel != nil {
            budget = newSlots
            changes.startBudget = newSlots
        }
        return changes
    }

    /// Read Label: starts the prompt budget if it hasn't started, for a
    /// scan with one photo.
    public mutating func readLabel() -> Changes {
        guard budget == nil, !slots.isEmpty else { return Changes() }
        budget = slots
        return Changes(startBudget: slots)
    }

    /// Stops everything and empties the slots.
    public mutating func cancel() -> Changes {
        let changes = Changes(stopReading: reading, dropBudget: budget != nil)
        self = EarlyScanWork()
        return changes
    }
}
