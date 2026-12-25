---
id: 1
group: "food-detail"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 4
execution_profile: "standard-implementation"
---
# Shared read-only food detail

## Objective
Grow `FoodInspector` into the shared read-only detail of a food or recipe (plan 75, "Shared food detail"): add Log…, a recipe's Method and Source, a food's Notes, serving weights rounded for display, and a compact wrapper for pushing it on iPhone with Edit, Favourite and Share Recipe in its toolbar.

## Skills Required
SwiftUI forms, toolbars and navigation on iOS and macOS.

## Acceptance Criteria
- [ ] `HealthTracker/Foods/FoodInspector.swift` (renamed to `FoodDetail` if that reads better; update every caller) takes `onEdit` and `onLog`. Its top section has Edit… (`inspector-food-edit`, kept) and Log… (`food-detail-log`). Log… is always enabled.
- [ ] New sections, each only when it has content: Method (`recipeMethod`, multi-line, text selection enabled, `food-detail-method`), Source (`recipeSourceURL` as a `Link` when `URL(string:)` gives an http or https URL, else plain text), Notes (`notes`). No other new rows.
- [ ] Serving weights and volumes show at most one decimal (`.number.precision(.fractionLength(0...1))`), display only; nothing writes.
- [ ] A compact wrapper view (for example `FoodDetailScreen`) shows the same content for a push: inline navigation title of the food's name; trailing navigation-bar Edit (`food-detail-edit`); toolbar Favourite toggle (`food-detail-favorite`, title and symbol from `Favorites.title(for:)`/`Favorites.systemImage(for:)`, action `Favorites.toggle` with the environment's model context and undo manager); `ShareRecipeButton` for a recipe whose `RecipeShareExporter.problem(for:)` is nil.
- [ ] No writes to the food apart from the Favourite toggle (grep the file: no `edit(undoManager:` other than inside `Favorites.toggle`, no `insert`/`delete`).
- [ ] Strings follow `docs/ui-text.md` (title case, one "…" only on Log… and Edit…, Canadian spelling).
- [ ] The app can't be built on Linux: say so; verification is the Mac VM `build` job (task 6/7 run it) or CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI only, warning-free on iOS 27 and macOS 27. No HealthCore or HealthStore change.

## Input Dependencies
None.

## Output Artifacts
The shared detail view with `onEdit`/`onLog`, and the compact wrapper, used by task 3.

## Implementation Notes
<details>
- Read `FoodInspector.swift`, `HealthTracker/Inspector/InspectorPane.swift`, `HealthTracker/Foods/Favorites.swift`, and `ShareRecipeButton` (grep `struct ShareRecipeButton`) first.
- Keep `InspectorPane` as the container; the compact wrapper can simply be the same view inside `.navigationTitle(food.name)` with `.navigationBarTitleDisplayMode(.inline)` under `#if os(iOS)` and a `.toolbar`. The pane's own title header stays (long names wrap).
- `recipeMethod`, `recipeSourceURL` and `notes` are public properties on `Food` (`Packages/HealthStore/Sources/HealthStore/SchemaV13.swift`).
- The existing `amountText(for:)` uses `grams.formatted()`; change it to the fraction-length format.
- The Favourite row (`LabeledContent("Favourite", …)`) can stay.
- Don't add Delete (plan 72 owns delete confirmation).
- Don't touch `FoodsView` here; task 3 wires the callbacks. Keep the existing call site compiling by passing a no-op or the new closure.
</details>
