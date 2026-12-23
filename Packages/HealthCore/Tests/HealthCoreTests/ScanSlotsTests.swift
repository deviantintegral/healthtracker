import HealthCore
import Testing

/// Which slot a photo goes into on the Mac's Scan Label sheet.
struct ScanSlotsTests {
    @Test func aSlotsOwnButtonReplacesOnlyThatSlot() {
        var slots = ScanSlots(front: "old front", panel: "panel")
        slots[.front] = "new front"
        #expect(slots == ScanSlots(front: "new front", panel: "panel"))
        slots[.panel] = nil
        #expect(slots == ScanSlots(front: "new front", panel: nil))
        #expect(!slots.isEmpty)
        slots[.front] = nil
        #expect(slots.isEmpty)
    }

    @Test func photosIntoAnEmptyScanAreGuessed() {
        let empty = ScanSlots<String>()
        #expect(empty.placement(forAdding: 0) == nil)
        #expect(empty.placement(forAdding: 1) == .guess)
        #expect(empty.placement(forAdding: 2) == .guess)
    }

    @Test func oneMorePhotoFillsTheEmptySlotPanelFirst() {
        #expect(ScanSlots(front: "front", panel: nil).placement(forAdding: 1) == .slot(.panel))
        #expect(ScanSlots(front: nil, panel: "panel").placement(forAdding: 1) == .slot(.front))
        // Both full: the front is replaced, as before.
        #expect(ScanSlots(front: "front", panel: "panel").placement(forAdding: 1) == .slot(.front))
    }

    @Test func twoPhotosAtOnceAreAlwaysGuessed() {
        #expect(ScanSlots(front: "front", panel: nil).placement(forAdding: 2) == .guess)
        #expect(ScanSlots(front: "front", panel: "panel").placement(forAdding: 3) == .guess)
    }

    @Test func theBarcodesPhotoIsNeverKept() {
        // Two dropped photos, one showing the barcode: the other keeps the
        // slot it was given, whichever that is.
        let dropped = ScanSlots(front: "front", panel: "barcode")
        var slots = ScanSlots<String>()
        slots.fill(from: dropped) { $0 == "barcode" }
        #expect(slots == ScanSlots(front: "front", panel: nil))

        slots = ScanSlots()
        slots.fill(from: ScanSlots(front: "barcode", panel: "panel")) { $0 == "barcode" }
        #expect(slots == ScanSlots(front: nil, panel: "panel"))

        // A photo the user put in a slot stays.
        slots = ScanSlots(front: "mine", panel: nil)
        slots.fill(from: ScanSlots(front: "front", panel: "panel")) { $0 == "barcode" }
        #expect(slots == ScanSlots(front: "mine", panel: "panel"))
    }

    @Test func swapExchangesFrontAndPanel() {
        var slots = ScanSlots(front: "a", panel: nil)
        slots.swap()
        #expect(slots == ScanSlots(front: nil, panel: "a"))
    }
}
