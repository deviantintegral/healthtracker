---
id: 3
group: "scan-sheet"
dependencies: [2]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# Product Found step: nutrition, editable name, Save words, haptic

## Objective
Rebuild Scan Food's found step (B1, B9 found-step words, B20 haptic): title "Product Found", Name and Brand fields pre-filled with re-cased text, read-only nutrition, "Save" / "Save and Check Label", and a success haptic on a barcode read.

## Skills Required
SwiftUI (iOS and macOS) and XCUITest.

## Acceptance Criteria
- [ ] Title "Product Found". Name and Brand are `TextField`s pre-filled with `ProductNameCasing.display` of the product's; Save is disabled while Name is blank.
- [ ] A Nutrition section shows Energy (user's energy unit), Fat, Carbohydrate, Protein per serving when the product's serving has a weight or volume (scaled with `ServingScaler`), else per 100 g/ml, with a header naming which; Serving and Package rows when present; a missing value shows "—".
- [ ] The button reads "Save", or "Save and Check Label" with a panel photo; identifiers `barcode-save` and `barcode-check-label` unchanged. Save passes the edited name and brand to `BarcodeFoodStore.food`, in the same undoable edit as today.
- [ ] `.sensoryFeedback(.success, trigger:)` fires when a barcode is read (live scanner or photo).
- [ ] `BarcodeTests` updated: "PEANUT BUTTER" lookups become "Peanut Butter"; a gate test asserts the nutrition rows and that an edited name is saved; `testEvidenceScanFoodStepsDark` and `testEvidenceDarkAppearanceScreenshots` capture Product Found (light and dark via `setAppearance(_:in:)`). `ScanFlowTests`'s "PEANUT BUTTER" check updated.
- [ ] `scripts/mac-vm/run.sh build` shows no warnings; `ios --changed` and `macos --changed` pass (or exit 75: leave to CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Scanning/ScanFoodSheet.swift` (`foundStep`, `title`, toolbar, `save`, `found`). UI text per `docs/ui-text.md`. No nutrition maths in the view beyond calling `ServingScaler`.

## Input Dependencies
Task 2.

## Output Artifacts
The new found step that task 4 adds Use Existing to.

## Implementation Notes
<details>
- Keep the step shared with Add Food (`reads: .now`): Save still calls `onChoose`.
- Hold name and brand in `@State`, set when `found` moves to `.found(product)`.
- Format values as `CorrectionReview.value` does (`energyUnit.format(kilocalories:)`, `nutrient.format`).
- Haptic: one `@State` counter bumped in `found(_:front:)`; `.sensoryFeedback(.success, trigger: counter)` on the scanner view. It's a no-op on the Mac and in the Simulator: note it as unverified for the PR.
- Mac sheet min width is 460: check the fields don't truncate in the evidence screenshots.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality; do not test framework behaviour, trivial getters/setters or static configuration. Combine related scenarios into one test where it reads well.
</details>
