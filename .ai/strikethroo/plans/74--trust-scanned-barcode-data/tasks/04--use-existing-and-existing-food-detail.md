---
id: 4
group: "scan-sheet"
dependencies: [3]
status: "in-progress"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# Use Existing on Product Found, and opening an existing food

## Objective
B13 and B20: list the user's foods that probably are the scanned product, with Use Existing; and when the barcode finds the user's own food from Foods, open its detail on iPhone.

## Skills Required
SwiftUI and XCUITest.

## Acceptance Criteria
- [ ] Product Found runs `Food.duplicateCandidates` with the edited name and brand and the product's values (debounced as `FoodForm.findDuplicates` does) and, when there are matches, shows them above the product with **Use Existing** only (no Update Existing).
- [ ] Use Existing, in one `modelContext.edit(undoManager:)`: `BarcodeFoodStore.keep(gtin, on: food)`, and with a panel photo `PendingScan.queue(... food: food ...)`; then `onChoose(food)` and close. No new food is created. One Undo on the Mac reverses it.
- [ ] `ScanFoodSheet` reports the user's own food found by barcode through a separate callback (defaulting to `onChoose`). Foods, on compact width, opens plan 75's read-only food detail for it; on regular width it selects it as today. If plan 75 hasn't merged, it keeps today's highlight and the PR says so.
- [ ] A seed (e.g. `-seed-own-peanut-butter`) adds a hand-entered "Peanut Butter" by Kraft with no barcode; a `BarcodeTests` gate test chooses Use Existing and asserts the food now has the barcode and no second peanut butter exists; evidence captures the match section in light and dark.
- [ ] `scripts/mac-vm/run.sh build`, `ios --changed`, `macos --changed` pass (or exit 75).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`ScanFoodSheet.swift`, `HealthTracker/Foods/FoodsView.swift` (`.scan` presenter), `HealthTracker/App/UITestSeed+Barcodes.swift`. Reuse `DuplicateRow` (in `PossibleDuplicateSection.swift`) or extract its row so the look matches.

## Input Dependencies
Task 3. Plan 75 (soft) for the food detail.

## Output Artifacts
Use Existing on the found step; the existing-food callback.

## Implementation Notes
<details>
- `BarcodeFoodStore.keep` returns false if another food has the barcode (sync race): still use the chosen food.
- Guard against a match deleted meanwhile, as `PossibleDuplicateSection.liveDuplicates` does with a `@Query`.
- Add the seed to `UITestSeed+Barcodes.swift` (mapped to BarcodeTests) and call it from where the other seeds run (`HealthTrackerApp.swift` ~line 87).

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality; do not test framework behaviour, trivial getters/setters or static configuration. Combine related scenarios into one test where it reads well.
</details>
