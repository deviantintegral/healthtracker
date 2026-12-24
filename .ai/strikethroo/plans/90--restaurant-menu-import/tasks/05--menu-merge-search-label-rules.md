---
id: 5
group: "core-rules"
dependencies: [2]
status: "completed"
created: 2026-12-24
skills:
  - swift
  - swift-testing
complexity_score: 3
execution_profile: "standard-implementation"
---
# Merge, search and label rules for menu items

## Objective
Add the small HealthCore rules the store and the screens need: how Add to Menu and Replace Menu combine items, how saved menus are searched, and how a menu item maps to a food's label.

## Skills Required
Swift (Foundation only) and Swift Testing.

## Acceptance Criteria
- [x] `RestaurantMenuMerge.adding(_ new: [RestaurantMenuItem], to saved: [RestaurantMenuItem]) -> [RestaurantMenuItem]`: an item whose `key` matches a saved one replaces it in place; other new items are appended in their order; saved items not in the import are kept. `replacing` is simply the new items.
- [x] `RestaurantMenuSearch.search(_ query: String, in menus: [(name: String, identifier: String, items: [RestaurantMenuItem])], limit: Int) -> [RestaurantMenuSearch.Result]`: every word of the query must prefix-match a word of the restaurant name or the item name, case- and diacritic-insensitively, using the same word rules as `SearchText.matches`; "juniper burger" finds burgers at Juniper Lane Grill; an empty or whitespace query returns nothing. Results put item-name matches before matches that needed the restaurant name, then follow menu order, and stop at `limit`.
- [x] `RestaurantMenuItem.itemID(menuIdentifier:)` returns `"<menuIdentifier>/<key>"`, and a helper splits an ID back into its two parts (the key may itself contain `/`).
- [x] `RestaurantMenuItem.labelBasis` returns `.serving(ServingSize(name:grams:milliliters:kind: .serving))` with the name being `servingText` or, when there is none, the text "1 serving"; `RestaurantMenuItem.matchesLabel(basis:nutrients:)` is true when a food's basis weight and every nutrient the item has are equal within 0.01 (a nutrient the food has and the item lacks does not count as a difference).
- [x] `cd Packages/HealthCore && swift test` passes with no new warnings; tests are in `Tests/HealthCoreTests/RestaurantMenuRulesTests.swift`.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Foundation only. Find `SearchText` with `grep -rn "enum SearchText\|struct SearchText" Packages/HealthCore/Sources` and reuse its word splitting and folding.
- "1 serving" is stored text, like other serving names; check how the label scan names a serving with no printed name (`grep -rn '"1 serving"\|1 serving' Packages/HealthCore/Sources | head`) and use the same constant if one exists.

## Input Dependencies
Task 2: `RestaurantMenuItem`.

## Output Artifacts
`RestaurantMenuMerge`, `RestaurantMenuSearch`, `itemID`, `labelBasis`, `matchesLabel` for tasks 6, 7, 13, 15, 16 and 17.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- Files: `RestaurantMenus/RestaurantMenuMerge.swift`, `RestaurantMenuSearch.swift`, and an extension file for the item's ID and label mapping.
- `Result` carries the menu's identifier and name, the item and nothing else; screens format the row.
- Keep ranking simple and documented; do not copy the reference catalogue's everyday-forms ranking.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality, integration points and complex validation; do not test framework behaviour, simple CRUD, trivial getters/setters, static configuration or anything that would break immediately if wrong. Combine related scenarios into one test where it reads well; favour critical-path coverage over per-method tests. Use Swift Testing (`@Test`, `#expect`) in packages.

</details>
