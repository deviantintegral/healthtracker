---
id: 7
group: "storage"
dependencies: [5, 6]
status: "completed"
created: 2026-12-24
skills:
  - swiftdata
  - swift-testing
complexity_score: 4
execution_profile: "demanding"
---
# Copy a menu item into My Foods

## Objective
Add the HealthStore helper that copies a menu item into a `Food` the first time it is used and reuses that copy afterwards, the way `ReferenceFoodStore.food(for:in:)` does for reference foods, including the case where the menu's values have changed since the copy was made.

## Skills Required
SwiftData and the app's undo and recipe-recalculation conventions, tested with Swift Testing on macOS.

## Acceptance Criteria
- [x] `RestaurantFoodStore.status(of:in menu:context:)` returns `.new`, `.copied(Food)` when the oldest food with the item's ID still matches the item (`RestaurantMenuItem.matchesLabel`), or `.changed(Food)` when such a food exists but its label differs.
- [x] `RestaurantFoodStore.food(for:in menu:named:context:)` returns the matching copy when there is one and otherwise inserts a new `Food` with the given name (the item's name unless the user edited it), `brand` set to the menu's name, the item's `labelBasis` and nutrients, and `menuItemID` set. New foods are inserted directly, as `BarcodeFoodStore` does.
- [x] `RestaurantFoodStore.update(_ food:from:)` applies a changed item to an existing copy only through `Food.replaceLabel`, so recipes that use the food are recalculated; `addAsNew(...)` inserts a second food with the same `menuItemID`, after which `status` reports `.copied` for the newest matching food.
- [x] Wrapped in one `ModelContext.edit(undoManager:_:)` with a log (`FoodEntry.log`), copying and logging undo together in one step, leaving no food and no entry.
- [x] Tests in `RestaurantFoodStoreTests.swift` cover: first use creates exactly one food with the restaurant as its brand; second use reuses it; a replaced menu with changed values reports `.changed`, and update changes the food's label and a recipe containing it; add as new keeps the old food untouched; deleting the menu leaves the food usable; two sync-made copies resolve to the oldest.
- [x] Verification: `scripts/mac-vm/run.sh packages HealthStore --filter RestaurantFoodStore` passes (exit 75: say so and rely on CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- HealthStore only; no UI frameworks. Read `ReferenceFoodStore.swift` and `BarcodeFoodStore.swift` and mirror their shape, naming and doc comments.
- `Food.replaceLabel` is in HealthStore; read what it expects (a label draft type) and build it from the item.
- `menuItemID` is `internal(set)`: only this store and the backup restorer write it.

## Input Dependencies
Tasks 5 and 6: `itemID`, `labelBasis`, `matchesLabel`, `RestaurantMenu`, `Food.menuItemID`.

## Output Artifacts
`RestaurantFoodStore` for tasks 15, 16 and 17.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- File: `Packages/HealthStore/Sources/HealthStore/RestaurantFoodStore.swift`.
- When an item has no gram or millilitre weight, the food's basis is a serving with no weight; that is allowed today (the food logs by servings and `LabelChecker` flags the missing weight). Don't invent a weight.
- Fetch by `menuItemID` with a predicate and sort by `createdAt`, as `ReferenceFoodStore` does for `referenceID`.
- The merge of duplicate foods keeps only the kept food's IDs (`DuplicateFoods.swift`); check that `Food.merge` doesn't need a change for `menuItemID` and, if it copies `referenceID` explicitly, treat `menuItemID` the same way.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality, integration points and complex validation; do not test framework behaviour, simple CRUD, trivial getters/setters, static configuration or anything that would break immediately if wrong. Combine related scenarios into one test where it reads well; favour critical-path coverage over per-method tests. Use Swift Testing (`@Test`, `#expect`) in packages.

</details>
