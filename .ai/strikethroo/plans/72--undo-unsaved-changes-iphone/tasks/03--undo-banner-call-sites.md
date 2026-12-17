---
id: 3
group: "banner"
dependencies: [2]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 5
execution_profile: "standard-implementation"
---
# Offer Undo after every delete and destructive edit on iOS

## Objective
Wire the shared Undo banner into the Log (meals), Foods, Weight and Settings > My Goals for every delete and destructive edit, set missing undo action names, and give Edit mode's Merge button its count.

## Skills Required
SwiftUI.

## Acceptance Criteria
- [ ] Log: Delete Meal (after its existing dialog) offers "Deleted Breakfast" in plan 70's banner slot (newest banner wins; changing day hides it). Deleting logged foods is plan 70's (A9): leave it; only if it isn't on `main` when this task runs, add it here too.
- [ ] Foods: deleting foods or recipes (swipe, context menu) offers "Deleted Oikos Yogurt" / "Deleted 3 Foods"; dismissing scans (swipe, context menu) offers "Dismissed scan" / "Dismissed 2 scans"; `PendingScanReview` gains `onDismissScan`, and Foods offers the banner when its Dismiss is used; Merge Foods offers "Merged 2 foods into <kept name>".
- [ ] Weight: deleting weights (swipe, context menu) offers "Deleted weight" / "Deleted 3 weights".
- [ ] Settings > My Goals: `WeightGoalSettingsSection` takes an optional `onClear` callback; `MyGoalsSettingsView` hosts the banner ("Cleared weight goal"); `WelcomeView` passes none.
- [ ] Action names set where missing: "Delete Food" (foods; "Delete Foods" for several is fine), "Delete Weight", "Dismiss Scan", "Merge Foods" if not already set.
- [ ] Edit mode's bottom-bar Merge button reads "Merge \(n) Foods…" (inflected), identifier `merge-foods-bar` kept.
- [ ] Message casing matches plan 70's ("Deleted 2 Foods"). All messages use `String(localized:)` whole sentences with inflection; Canadian English; checked against `docs/ui-text.md`.
- [ ] Mac VM: `scripts/mac-vm/run.sh build` passes (75 = no VM).

## Technical Requirements
- Every change stays inside the existing `ModelContext.edit(undoManager:_:)` calls; offer after the call through task 2's helper (it skips the offer when nothing was registered).
- macOS: no banner (the modifier is a no-op), but the action names apply there too.
- Leave the food-in-use confirmation to task 4: here Foods' `delete(_:)` just offers the banner after deleting.

## Input Dependencies
Task 2.

## Output Artifacts
Banner offers on four screens; `onDismissScan`; `onClear`.

## Implementation Notes
<details>
Call sites (line numbers at a40ac8c; re-grep):
- `HealthTracker/Log/LogView.swift`: `deleteMeal(_:)` ~387; use the banner state plan 70 added for its logged-food delete banner (one slot, newest wins).
- `HealthTracker/Foods/FoodsView.swift`: `delete(_:)` ~720, `PendingScanActions.dismiss` calls ~157 and ~544, merge ~362, `.onDeleteCommand` ~207 (Mac only; no banner, but set the action name), bottom bar ~292.
- `HealthTracker/Scanning/PendingScansSection.swift`: `PendingScanReview` ~142, `dismissScan()` ~411, `PendingScanActions.dismiss` ~428 (set action name there).
- `HealthTracker/Weight/WeightView.swift`: `delete(_:)` ~183.
- `HealthTracker/Settings/WeightGoalSettingsSection.swift` `clear()` ~190; `MyGoalsSettingsView.swift` ~13; `Onboarding/WelcomeView.swift` ~206.
- Meal name in the message: `meal.mealType.name`. Food name: `food.name`. For mixed counts use the plural form.
- Read the plan's "Undo after every destructive action (iOS)" section.
</details>
