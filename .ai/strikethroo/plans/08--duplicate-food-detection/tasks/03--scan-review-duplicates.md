---
id: 3
group: "app-ui"
dependencies: [2]
status: "completed"
created: 2026-12-04
skills:
  - swiftui
complexity_score: 6
complexity_notes: "Touches the scan review, the Food form and both scan entry points (Foods list and Add Food picker); kept as one task because the three actions share one section and one callback path."
---
# Possible Duplicate section in the scan review

## Objective
When a scan's review form is open, show up to 3 likely duplicate Foods in a "Possible Duplicate" section, each with Use Existing and Update Existing, while the normal Save still saves as new.

## Skills Required
swiftui.

## Acceptance Criteria
- [ ] The scan review form (not New Food or Edit Food) shows a "Possible Duplicate" section at the top when HealthStore returns candidates, and no section at all when it doesn't. Candidates are recomputed as the name, brand, basis or nutrients change, including on the blank fallback form.
- [ ] Each row shows the thumbnail (if any), name, brand, energy per its label basis in the user's energy unit, the logged count, and a plain-language reason; rows are VoiceOver-labelled and don't rely on colour.
- [ ] Use Existing discards the scan. From the Add Food picker it continues to the amount step with that Food; from the Foods list it closes the review and selects that Food.
- [ ] Update Existing asks for confirmation with a plain summary, applies `replaceLabel` inside `modelContext.edit(undoManager:)` (one undo step), closes the review and selects the Food.
- [ ] Save as New is the form's unchanged Save.
- [ ] Accessibility identifiers for the UI test: `duplicate-section`, `duplicate-row-<name>`, `duplicate-use-<name>`, `duplicate-update-<name>`, `duplicate-update-confirm`.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI, SwiftData `@Query`, the existing `FoodForm`, `ScanReviewSheet`, `CaptureSheet`, `EntryForm`, `FoodsView`.

## Input Dependencies
Task 2's `Food.duplicateCandidates` and `Food.replaceLabel`.

## Output Artifacts
Duplicate section view and the review/capture callbacks used by task 5's UI test.

## Implementation Notes
<details>
- Generalise `CaptureSheet`/`ScanReviewSheet`'s `onSave: (Food) -> Void` into a callback that receives the chosen Food for all three outcomes (new, existing, updated), so `EntryForm` continues to the amount step and `FoodsView` selects it.
- `FoodsView` currently ignores the scan's saved Food; pass a callback that sets `selection = [food.persistentModelID]`.
- The section lives inside `FoodForm`'s `Form`, so it needs the live draft: give `FoodForm` an optional `duplicates` content builder or closure that receives the current draft, used only by the scan review.
- Confirmation: `.confirmationDialog` or `.alert` on the form, with the message "Replaces the nutrition and photo of <name>. Its name stays the same, and past log entries don't change."
- App code can't be built in the Linux VM; only CI verifies it.
</details>
