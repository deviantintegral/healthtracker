---
id: 5
group: "app"
dependencies: [2]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
complexity_score: 4
---
# Favourites in Foods

## Objective
Let the user star foods from the Foods list and the Food form, and filter Foods to favourites.

## Skills Required
SwiftUI lists, context menus, swipe actions, toolbars.

## Acceptance Criteria
- [x] Favourite rows show a star (with an accessibility label, not colour alone).
- [x] The context menu offers Add to Favourites / Remove from Favourites; iOS rows have a leading swipe action for the same.
- [x] `FoodForm` has a Favourite toggle, carried by `FoodDraft.isFavorite`.
- [x] A Favourites filter toggle in the toolbar; with it on and no favourites, a "No Favourites" empty state explains how to add one. The search empty state still applies.
- [x] Every change goes through `modelContext.edit(undoManager:)` with an undo action name.
- [x] CI compiles the app on iOS and macOS.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI.

## Input Dependencies
Task 2.

## Output Artifacts
Updated `FoodsView`, `FoodForm`, `FoodDraft`; identifiers `food-favorite-<name>`, `foods-favorites-filter`, `food-form-favorite` for task 8. A shared favourite-toggling helper reused by tasks 4, 6 and 7.

## Implementation Notes
<details>

- UI text uses Canadian spelling ("Favourites"); code uses `isFavorite`.
</details>
