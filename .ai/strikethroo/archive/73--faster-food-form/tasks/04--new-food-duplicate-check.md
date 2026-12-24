---
id: 4
group: "food-form"
dependencies: [3]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 4
execution_profile: "standard-implementation"
---
# Duplicate check in New Food with Show Food

## Objective
While a new food is typed in New Food from Foods, show the best existing match ("You already have …") with a Show Food button that closes New Food without saving and selects that food (plan 73, B12).

## Skills Required
SwiftUI.

## Acceptance Criteria
- [ ] `FoodForm`'s duplicate behaviour has three cases: none, scan review (today's `DuplicateActions` and Possible Duplicate section, unchanged), and new food with a show action `(Food) -> Void`.
- [ ] In the new-food case the existing debounced `findDuplicates` runs on the draft (via `Food.duplicateCandidates`) when the name isn't empty; the best live candidate (skip deleted or no-longer-fetched foods, as `PossibleDuplicateSection.liveDuplicates` does) shows after Brand as "You already have \(name) (\(brand))." or without the brand part, with a "Show Food" button (identifier `duplicate-show-\(name)`; row `new-food-duplicate`).
- [ ] `NewFoodSheet` takes an optional show action; with none, no duplicate search runs (recipe editor's picker stays as is). `FoodsView` passes one that sets `sheet = nil` and calls `select(_:)`.
- [ ] Edit Food shows no duplicate row. Nothing is written by the row or Show Food.
- [ ] Mac VM `build` shows no warnings.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Foods/FoodForm.swift`, `HealthTracker/Foods/FoodsView.swift` (`NewFoodSheet`, the `.new` sheet case), possibly `HealthTracker/Scanning/*` call sites (`ScanReviewSheet`, `PendingScansSection`) for the enum change.

## Input Dependencies
Task 3 (same file; avoid conflicts).

## Output Artifacts
New Food duplicate row tested in task 5.

## Implementation Notes
<details>
- Suggested enum: `enum DuplicateCheck { case scanReview(DuplicateActions); case newFood(show: (Food) -> Void) }`, stored as optional. Update `.task(id:)` and `findDuplicates` guards accordingly.
- Use a `@Query` of foods (or re-check `isDeleted`) to drop stale candidates when another window merges or deletes one.
- Show Food must bypass plan 72's discard confirmation if 72 has landed: dismiss through whatever bypass it provides; otherwise plain `dismiss` via the presenter setting `sheet = nil`.
- `docs/ui-text.md`: "Show Food" is a verb + object; sentence case with a full stop for the row's text.
- Plan 70 may later pass its own action from Add Food; keep the closure generic.
</details>
