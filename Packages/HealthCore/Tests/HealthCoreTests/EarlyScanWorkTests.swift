import HealthCore
import Testing

/// Which early work a prepared label scan keeps as photos come and go
/// (plan 56): OCR follows the photo, the prompt budget the slots.
struct EarlyScanWorkTests {
    typealias Work = EarlyScanWork<String>
    typealias Changes = Work.Changes

    @Test func eachNewPhotoIsReadAndTheBudgetStartsOnceBothSlotsAreFull() {
        var work = Work()
        #expect(work.update(ScanSlots(front: "front", panel: nil)) == Changes(startReading: ["front"]))
        #expect(work.budget == nil)
        #expect(work.update(ScanSlots(front: "front", panel: "panel")) == Changes(
            startReading: ["panel"], startBudget: ScanSlots(front: "front", panel: "panel")
        ))
        #expect(work.reading == ["front", "panel"])
        // The same photos again change nothing, and Read Label waits for
        // the budget already running.
        #expect(work.update(ScanSlots(front: "front", panel: "panel")) == Changes())
        #expect(work.readLabel() == Changes())
    }

    @Test func replacingOrRemovingAPhotoStopsItsReadingAndRedoesTheBudget() {
        var work = Work()
        _ = work.update(ScanSlots(front: "front", panel: "panel"))
        #expect(work.update(ScanSlots(front: "retaken", panel: "panel")) == Changes(
            startReading: ["retaken"], stopReading: ["front"], dropBudget: true,
            startBudget: ScanSlots(front: "retaken", panel: "panel")
        ))
        // With one photo left, the budget waits for Read Label.
        #expect(work.update(ScanSlots(front: "retaken", panel: nil)) == Changes(stopReading: ["panel"], dropBudget: true))
        #expect(work.budget == nil)
        #expect(work.reading == ["retaken"])
        #expect(work.readLabel() == Changes(startBudget: ScanSlots(front: "retaken", panel: nil)))
        #expect(work.readLabel() == Changes())
    }

    @Test func swappingKeepsEachPhotosReadingButRedoesTheBudget() {
        var work = Work()
        _ = work.update(ScanSlots(front: "a", panel: "b"))
        // The budget reads front and panel differently, so it's redone;
        // OCR moves with its photo.
        #expect(work.update(ScanSlots(front: "b", panel: "a")) == Changes(dropBudget: true, startBudget: ScanSlots(front: "b", panel: "a")))
        #expect(work.reading == ["a", "b"])
    }

    @Test func aPhotoInBothSlotsIsReadOnce() {
        var work = Work()
        #expect(work.update(ScanSlots(front: "same", panel: "same")) == Changes(
            startReading: ["same"], startBudget: ScanSlots(front: "same", panel: "same")
        ))
        // It stays read while it's in either slot.
        #expect(work.update(ScanSlots(front: nil, panel: "same")) == Changes(dropBudget: true))
    }

    @Test func cancellingStopsEverything() {
        var work = Work()
        _ = work.update(ScanSlots(front: "front", panel: "panel"))
        #expect(work.cancel() == Changes(stopReading: ["front", "panel"], dropBudget: true))
        #expect(work.reading.isEmpty)
        #expect(work.budget == nil)
        #expect(work.slots.isEmpty)
        // Nothing to read, so Read Label starts nothing.
        #expect(work.readLabel() == Changes())
        #expect(work.cancel() == Changes())
    }
}
