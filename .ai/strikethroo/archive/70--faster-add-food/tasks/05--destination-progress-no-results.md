---
id: 5
group: "add-food"
dependencies: [1, 4]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 5
execution_profile: "standard-implementation"
---
# Destination subtitle, search progress row, and New Food and Quick Calories when nothing matches

## Objective
Show where Add Food logs to, show progress while Reference Foods search, and offer New Food (named from the search) and Quick Calories (plan 83) beside Scan Food when nothing matches. Plan 70, findings A3, A15 and A4.

## Skills Required
SwiftUI.

## Acceptance Criteria
- [ ] iOS: `.navigationSubtitle` with task 1's destination text ("Lunch · Today") derived from `EntryDestination` (meal's type and logged day, or the empty meal's type and day). macOS: the same text as the list's first, non-selectable caption row (`entry-destination`).
- [ ] While searching and `referenceResults.isCurrent(for: searchText)` is false, a row with a `ProgressView` and "Searching Reference Foods…" (`entry-searching`) shows.
- [ ] The no-results view offers New Food (`entry-no-results-new-food`), Quick Calories (`entry-no-results-quick-calories`, only if plan 83's form is on `main`; otherwise leave it out and say so in the PR) and Scan Food (unchanged identifier); description "Check the spelling or try a new search, or add the food yourself."
- [ ] The No Foods view offers New Food (`entry-empty-new-food`) beside Scan Food, and its text no longer sends the user to the Foods section.
- [ ] New Food opens `FoodForm` titled "New Food" with the trimmed search text as the name; Save inserts `draft.makeFood()` in its own edit (action name "New Food"), then opens the amount screen for it. Cancelling the amount screen keeps the food.
- [ ] Quick Calories opens plan 83's form for the same destination; after it logs, the list shows the task 4 banner.
- [ ] All sheets from the list go through one `.sheet(item:)` with an enum (Scan Food, New Food, Quick Calories), with `.observes(...)` reading it (issue #34).
- [ ] `scripts/mac-vm/run.sh build` reports no warnings.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Never auto-save: New Food only pre-fills the name.
- Reuse `NewFoodSheet`'s insert (or `FoodForm` with the same save) rather than a second save path; plain new foods are inserted directly (CLAUDE.md).

## Input Dependencies
Task 1 (destination text), task 4 (banner and logging flow in `EntryForm`). Plan 83 for the Quick Calories button.

## Output Artifacts
Subtitle, progress row and empty-state actions, tested by task 7.

## Implementation Notes
<details>
Current empty states: `EntryForm.body`'s `.overlay` (`ContentUnavailableView` for No Foods and for no results, each with `scanButton(identifier:)`). Follow `RecipeEditor`'s Add Ingredient empty state (`ingredient-new-food`) for New Food.

Replace `@State scanning: Bool` with an optional enum used by the one `.sheet(item:)`; the scan's completion sets `chosenFood` as today. For New Food, after `FoodForm`'s save, close the sheet and set `chosenFood` to the inserted food so the amount screen opens (the scan path does the same).

`navigationSubtitle` is available on iOS 26+; deployment is iOS 27.
</details>
