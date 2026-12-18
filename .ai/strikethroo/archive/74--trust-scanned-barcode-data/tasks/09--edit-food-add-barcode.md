---
id: 9
group: "edit-food"
dependencies: [5]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 6
complexity_notes: "Extracting the barcode step so Scan Food and Add Barcode share it spans iOS (live scanner, Photos) and macOS (file, Photos, camera) code paths; kept as one task because the extraction and its only new caller must change together."
execution_profile: "standard-implementation"
---
# Edit Food: Add Barcode…

## Objective
B13: a food without a barcode can get one from Edit Food, saved through `BarcodeFoodStore.keep` in Edit Food's undoable edit.

## Skills Required
SwiftUI (iOS and macOS) and XCUITest.

## Acceptance Criteria
- [ ] Scan Food's barcode step is extracted into a view both Scan Food and a new barcode-only sheet use (iOS live scanner and Choose Photo of Barcode; Mac file, Photos and camera; stub buttons for tests). Scan Food behaves as before.
- [ ] Edit Food (only) shows **Add Barcode…** when the draft has no barcode. A read barcode another food has shows "\(name) already has this barcode." and isn't kept; otherwise it fills the Barcode row, removable until Save.
- [ ] Edit Food's save calls `BarcodeFoodStore.keep` inside its existing `edit(undoManager:)` beside `RecipeStore.foodDidChange`; Undo removes the barcode.
- [ ] A gate test (BarcodeTests or DuplicateFoodTests) adds the sample barcode to a seeded hand-entered food, saves, and scanning the sample barcode then finds that food; a second test shows the refusal message. Evidence captures the Add Barcode row.
- [ ] `build`, `ios --changed`, `macos --changed` pass (or exit 75).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`ScanFoodSheet.swift`, `HealthTracker/Foods/FoodForm.swift`, `FoodDraft.swift` (barcode stays read-only for `apply(to:)`), `FoodsView.swift` (`.editFood`). The sheet's presenter follows the issue #56 rule (one presenter outside the form) and `.observes` for issue #34.

## Input Dependencies
Task 5 (final barcode step strings). Reuses task 4's seeded hand-entered peanut butter if present.

## Output Artifacts
Add Barcode… in Edit Food.

## Implementation Notes
<details>
- Check "another food has it" with `BarcodeFoodStore.existingFood(for:in:)` excluding the edited food.
- FoodForm needs to know it's Edit Food: pass an explicit flag or closure (e.g. `addsBarcode: Bool`) rather than inferring from title.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality; do not test framework behaviour, trivial getters/setters or static configuration. Combine related scenarios into one test where it reads well.
</details>
