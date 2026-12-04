---
id: 4
group: "app"
dependencies: [3, 5]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
complexity_score: 4
---
# Add Food picker: Favourites, Recent and amount prefill

## Objective
Show Favourites and Recent above All Foods in `EntryForm` while the search is empty, with a star button on each row, and prefill the amount screen with the food's last amount.

## Skills Required
SwiftUI lists and `searchable`.

## Acceptance Criteria
- [x] With an empty search: Favourites, Recent, All Foods; empty sections are omitted. While searching: the plain filtered list.
- [x] Recent rows show the name, brand, last amount and its energy in the user's energy unit ("2 × 1 slice · 180 kcal").
- [x] Each row has a star button with a VoiceOver label ("Add to Favourites" / "Remove from Favourites") that toggles through `modelContext.edit(undoManager:)`.
- [x] Choosing any food opens `AmountForm` prefilled with `AmountPrefill.initialAmount`, falling back to the plan 3 default.
- [x] CI compiles the app on iOS and macOS.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI; `@Query` with `FoodEntry.recentHistory`.

## Input Dependencies
Task 3 (helpers) and task 5 (the shared favourite toggle).

## Output Artifacts
Updated `HealthTracker/Log/EntryForm.swift`; identifiers `entry-favorite-<name>`, `entry-recent-<name>`, `entry-food-<name>`, `entry-star-<name>` for task 8.

## Implementation Notes
<details>

- Give the row's main button and star button explicit styles (`.plain` / `.borderless`) so a tap on one doesn't trigger both on iOS.
- Keep the `entry-food-<name>` identifier on All Foods rows; LoggingFlowTests uses it.
</details>
