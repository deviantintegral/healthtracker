---
id: 6
group: "app"
dependencies: [4, 5]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
  - swiftdata
complexity_score: 5
---
# Foods screen and food form

## Objective
Replace the Foods placeholder with a searchable list of Foods and an add/edit form for name, brand, notes, label basis, serving sizes and nutrients in label order, with energy entry in kcal or kJ.

## Skills Required
swiftui (List, Form, searchable, sheets), swiftdata (`@Query`, model context edits).

## Acceptance Criteria
- [x] Foods list sorted by name, `.searchable` by name/brand, empty state with `ContentUnavailableView`.
- [x] Add (toolbar +) and edit (tap/double-click) open `FoodForm` in a sheet. Delete via swipe (iOS), context menu and Delete key (macOS). Deleting leaves logged entries intact (nullify).
- [x] `FoodForm`: name (required), brand, notes; basis picker (per serving with name and optional g/ml, per 100 g, per 100 ml); editable serving sizes list; nutrient fields in `Nutrient` order with unit labels; energy field in the chosen energy unit, stored as kcal.
- [x] All edits go through the main context (undoable). Cancel discards changes.
- [x] `FoodForm` is reusable by plan 5 (initialisable from a draft of value types).
- [x] Accessibility identifiers for the smoke test: `add-food`, `food-name`, `food-energy`, `food-save`.
- [x] CI builds the app.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Foods/FoodsView.swift`, `HealthTracker/Foods/FoodForm.swift`, `HealthTracker/Foods/FoodDraft.swift` (an editable value-type draft that applies to a `Food`).

## Input Dependencies
Tasks 04, 05.

## Output Artifacts
`FoodForm` and `FoodDraft`, reused by the Log screen's picker flow and plan 5.

## Implementation Notes
<details>
No unit tests: this is CRUD UI. The smoke test (task 09) covers create-food.
</details>
