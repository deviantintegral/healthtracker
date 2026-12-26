---
id: 4
group: "phase-2-fixes"
dependencies: [2]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 4
complexity_notes: "Refined 2026-12-25 from task 2's results."
execution_profile: "standard-implementation"
---
# Larger-text fixes: Foods, food form, scan review and Check Label

## Objective
Fix every problem "Phase 1 Results" records for Foods with To Review, a food's detail and form, the scan review with its flag, and Check Label, so they read and work at accessibility text sizes without changing the default-size or Mac layouts.

## Skills Required
`swiftui`: adaptive layout with Dynamic Type.

## Acceptance Criteria
- [x] Each "Phase 1 Results" row for these screens marked as a problem (not "issue") is fixed; rows marked OK are left alone.
- [x] Fixes use `ViewThatFits` or `AnyLayout` on `dynamicTypeSize.isAccessibilitySize`, let text wrap, and keep controls at full size. `git diff origin/main -- HealthTracker | grep -n "^+.*\(minimumScaleFactor\|\.dynamicTypeSize(\)"` prints only the day bar's existing scale factor, which moved and is off at accessibility sizes.
- [x] Accessibility identifiers and UI text are unchanged (unless `docs/ui-text.md` requires otherwise).
- [x] If a fixed state needs a different view to show it, the matching `LargerTextTests` step is updated.
- [x] `scripts/mac-vm/run.sh build` passes with no warnings, and `scripts/mac-vm/run.sh ios -only-testing:HealthTrackerUITests/LargerTextTests` shows the fixed screens (or exit 75: CI on the ready PR).

## Technical Requirements
iOS layout only; `isAccessibilitySize` is false on the Mac. No HealthCore change.

## Input Dependencies
Task 2's "Phase 1 Results" table, merged on `main`.

## Output Artifacts
Layout fixes in the app's views for these screens.

## Concrete Fixes

From the 2026-12-25 refinement. Each applies only at accessibility text sizes.

- `PendingScanRow` (`Scanning/PendingScansSection.swift`): the photo above the text.
- `ScanPhotosRow` (`Foods/FoodForm.swift`): the thumbnails above "Compare with Photos".
- `FlagNotes`, "Check the photo", Enter Barcode…, Edit Barcode… and Remove Barcode: the icon above the text, through one shared modifier.
- Food details (`Foods/FoodDetail.swift` or the view it uses): a sub-nutrient's value is indented as its name is.
- Listed In (`Scanning/BarcodeSupport.swift`): its value is leading, as the other rows' are.
- Not changed: Name and Brand (user's decision) and the barcode's line break (wider than the row).

## Implementation Notes
<details>
<summary>Guidance</summary>

- Start by re-reading "Phase 1 Results" and the screenshots for these screens; if `st-refine-plan 81` already rewrote this task with concrete fixes, follow those.
- B22: rows with a label, a trailing number field and a unit are the likely trouble spots in `FoodForm` and `NumberField`. Plan 73 keeps any VoiceOver work.
- If the screenshot shows a candidate already fine (another plan fixed it), record that and change nothing.
- Read `@Environment(\.dynamicTypeSize)` in the view and switch with `let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())`, or wrap alternatives in `ViewThatFits(in: .horizontal)` (as `EntryForm` and `TodayView` already do).
- Never add `.lineLimit(1)` to names; prefer wrapping.
</details>
