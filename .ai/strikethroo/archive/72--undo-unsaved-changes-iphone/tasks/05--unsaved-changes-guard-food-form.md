---
id: 5
group: "unsaved-changes"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 4
execution_profile: "standard-implementation"
---
# Unsaved-changes guard, food form and scan review

## Objective
Add the shared `guardsUnsavedChanges` modifier and apply it to the food form (New Food, Edit Food, To Review's draft and correction reviews) and to Add Food's scan review, including while the label is being read.

## Skills Required
SwiftUI (iOS and macOS sheets).

## Acceptance Criteria
- [ ] `HealthTracker/Shared/UnsavedChanges.swift`: a modifier taking `isDirty` and the dialog title (and optional message) that applies `interactiveDismissDisabled(isDirty)` and provides the Cancel action: dismiss at once when clean, else a `confirmationDialog` with destructive "Discard Changes" (dismisses) and cancel "Keep Editing". Identifiers: `discard-changes`, `keep-editing`.
- [ ] `FoodForm`: dirty when `draft != initialDraft`, or always when created with `startsDirty: true`. Titles: "Discard this new food?" (no existing food) or "Discard your changes to this food?".
- [ ] `ScanReviewSheet` passes `startsDirty: true` to its `FoodForm` with title "Discard this scan?" and message "The label reading and photos will be lost."; its reading phase's Cancel asks the same.
- [ ] `PendingDraftReview` and `CorrectionReview` start clean (closing keeps the scan in To Review).
- [ ] Meal, weight and amount forms are unchanged.
- [ ] Mac VM `build` passes (75 = no VM).

## Technical Requirements
- Escape on the Mac triggers the `cancellationAction` Cancel button, so it asks too; don't add a separate key handler.
- Apply the modifier to the sheet's root (outside the `NavigationStack`) so `interactiveDismissDisabled` takes effect.

## Input Dependencies
None.

## Output Artifacts
`guardsUnsavedChanges` modifier for task 6.

## Implementation Notes
<details>
- `HealthTracker/Foods/FoodForm.swift`: Cancel at ~118; `FoodDraft` is `Equatable` (`Foods/FoodDraft.swift`). Store `initialDraft` in `init`.
- `HealthTracker/Scanning/ScanReviewSheet.swift`: FoodForm at ~36, reading-phase Cancel at ~60.
- `HealthTracker/Scanning/PendingScansSection.swift`: FoodForm use at ~172 (`PendingDraftReview`); `CorrectionReview` ~244.
- Dialog titles are sentence case questions (rule 2); buttons title case (rule 1). A confirmation dialog attached to the Cancel button presents as a popover on iPad, which is fine.
- Read the plan's "Guard unsaved changes" section.
</details>
