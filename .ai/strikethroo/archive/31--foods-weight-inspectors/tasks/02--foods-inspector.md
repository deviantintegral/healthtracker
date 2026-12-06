---
id: 2
group: "foods-inspector"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - swiftui
complexity_score: 6
complexity_notes: "Two content types (user food or recipe, reference food) plus moving the inspector into FoodsView and iPad selection outside edit mode; kept as one task because they share FoodsView's selection wiring."
execution_profile: "standard-implementation"
---
# Foods inspector

## Objective
On the Mac and on iPad in regular width, the Foods inspector shows the selected food's or recipe's details with an Edit… button that opens the existing editor sheet, a selected reference food's details with Add to My Foods, "N Items Selected" for several, and the empty state for none. iPhone and compact iPad keep their sheets.

## Skills Required
SwiftUI views, List selection and the shared inspector.

## Acceptance Criteria
- [ ] New `HealthTracker/Foods/FoodInspector.swift` with `FoodInspector` (user food or recipe) and `ReferenceFoodInspector`.
- [ ] `ReferenceFoodDetail`'s sections are extracted into a shared view used by both the sheet and the inspector; the sheet looks and behaves as before (identifiers `reference-detail`, `reference-detail-name`, `reference-add`, `reference-excludes-fibre` keep working).
- [ ] `FoodsView` takes `inspectorShown: Binding<Bool>` and applies `.sectionInspector` itself (before `.sheet`); `SectionView` passes it and no longer wraps Foods.
- [ ] Where `inspectorAvailable`: double-click/Return on a food still opens its editor sheet; on a reference food, double-click/Return and Show Details… select it and show the inspector instead of the sheet. Compact width keeps the sheet.
- [ ] On iOS where the inspector is available and not in edit mode, the list has no primary action so a tap selects one row; edit mode keeps multiple selection for Merge. Tapping a scan row there still opens its review.
- [ ] `grep -rn "Binding(get" HealthTracker/Foods` prints nothing new.
- [ ] `cd Packages/HealthCore && swift test` passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- `HealthTracker/Inspector/SectionInspector.swift` (header comment) and `InspectorPane.swift` (`InspectorPane`, `InspectorEmptyState`, `InspectorMultipleSelection`, `InspectorNutrientRow`).
- `HealthTracker/Foods/FoodsView.swift` (`FoodListItem`, `FoodSheet`, `FoodRow`, `FoodThumbnail`, `Food.energySummary`, `Food.loggedDescription`), `HealthTracker/Foods/ReferenceFoods.swift` (`ReferenceFoodDetail`), `HealthTracker/Foods/StaleIngredientsWarning.swift`, `RecipeRating`, `EntryAmount.displayText` (`HealthTracker/Shared/Units.swift`).
- How `LogView.swift` switches the context menu's primary action by `usesInspector` on iOS, and clears selection when `inspectorAvailable` turns false.

## Input Dependencies
None.

## Output Artifacts
- `HealthTracker/Foods/FoodInspector.swift`; updated `FoodsView.swift`, `ReferenceFoods.swift`, `HealthTracker/Sections/SectionView.swift`.
- Identifiers for the UI test task: `inspector-food-edit` (Edit… button), `inspector-food-photo`, `inspector-food-ingredients` (the ingredients Section's rows: give each row `inspector-ingredient-<name>`), `inspector-food-logged`, `inspector-reference-add`, plus the shared `inspector-title`, `inspector-summary`, `inspector-empty`, `inspector-multiple`.

## Implementation Notes
<details>
<summary>Detailed guidance</summary>

App and UI code cannot be built on Linux; write careful, warning-free code. Never pass a freshly built `Binding(get:set:)` as a focused value or inspector binding (issue #194). Don't change `FoodRow`, `RecipeEditor` or `FoodForm`. Food saves go only through the existing sheets (`RecipeStore`); the inspector never writes a Food.

**FoodInspector (one of the user's foods)** — `InspectorPane(title: food.name, summary: food.brand)` then:
1. Photo: if `food.thumbnailData`, a Section with the image (decode like `FoodThumbnail` with `LabelImage.load(data:maxPixelSize:)`, larger, e.g. maxPixelSize 600, `.scaledToFit()`, max height ~180, rounded corners), accessibility label "Recipe photo"/"Product photo", identifier `inspector-food-photo`.
2. Details Section: `LabeledContent("Favourite", value: food.isFavorite ? "Yes" : "No")`; for a recipe: Servings (`recipeServings.formatted()`), Cooked weight if `recipeCookedWeightGrams` ("\(g.formatted()) g"), Rating if `RecipeRating.normalized(food.rating)` ("★ n", VoiceOver "Rated n of 5"); for a label food: "Label" = the basis ("Per <serving.name>", "Per 100 g", "Per 100 ml") and each of `food.servingSizes` as `LabeledContent(serving.name, value: grams)` (check `ServingSize`'s fields in HealthCore); then `LabeledContent("Logged", value: food.loggedDescription)` with identifier `inspector-food-logged`. Add `StaleIngredientsWarning(recipe: food)` for a recipe (it renders nothing when not stale).
3. Recipe: Section("Ingredients") listing `food.sortedIngredients`: `LabeledContent(ingredient.snapshot.name, value: ingredient.amount.displayText)`, identifier `inspector-ingredient-<name>`; if `ingredient.food == nil` add a secondary "Deleted" caption. If none: "No ingredients."
4. Section titled "Nutrients per serving" for a recipe, otherwise "Nutrients per <basis>" ("per 100 g", "per 100 ml", "per <serving name>"): `ForEach(food.nutrients.knownNutrients) { InspectorNutrientRow(nutrient:, amount:, incomplete: food.incompleteNutrients.contains(n), energyUnit:) }`, or "No nutrients recorded." when empty.
5. Section with `Button("Edit…", action: onEdit)` identifier `inspector-food-edit`.
`FoodInspector(food:, onEdit:)`; `FoodsView` passes `{ sheet = .edit(food) }`. Long names wrap (InspectorPane already does `fixedSize`); use `.multilineTextAlignment(.trailing)` on long values.

**Reference food** — Extract `ReferenceFoodDetail`'s Nutrition per 100 g, Portions and Data Source sections into `struct ReferenceFoodSections: View { let food: ReferenceFood; let source: ReferenceSourceInfo?; let energyUnit: EnergyUnit }` (a view whose body returns those `Section`s). `ReferenceFoodDetail` keeps its first Section (name + Source), then `ReferenceFoodSections`, and its own `.task` loading `source`. `ReferenceFoodInspector(food:, onAdd:)`: `InspectorPane(title: food.name, summary: food.dataset.localizedName) { ReferenceFoodSections(...); Section { Button("Add to My Foods", systemImage: "plus", action: onAdd).accessibilityIdentifier("inspector-reference-add") } }` with `.task(id: food.id) { source = await ReferenceSearch.catalogue()?.source(food.source) }`. `FoodsView` passes `{ _ = addToMyFoods([reference]) }` (the copy is then selected and the inspector shows it).

**FoodsView wiring**
- Add `@Binding var inspectorShown: Bool`, `@Environment(\.inspectorAvailable) private var usesInspector`.
- Inspector content: let foods = `selectedFoods`, refs = `selectedReferences`, scans selected; total = `selection.count`. total > 1 → `InspectorMultipleSelection(count: total)`; one food → `FoodInspector(...).id(food.persistentModelID)`; one reference → `ReferenceFoodInspector(...).id(reference.id)`; otherwise `InspectorEmptyState(hint: "Select a food to see its details.")`.
- Apply `.sectionInspector(isPresented: $inspectorShown) { inspector }` just before `.sheet(item: $sheet)`. Update `SectionView`: `FoodsView(newItem:, newFoodName:, inspectorShown: $inspectorShown)` with no `.sectionInspector` on that case. Update the comment in `SectionInspector.swift` that says Foods gets its inspector in SectionView (keep the edit additive: just that sentence).
- `showDetails(_ reference:)`: if `usesInspector` { `selection = [.reference(reference.id)]; inspectorShown = true` } else { `sheet = .reference(reference)` }. Use it for Show Details… and the primary action on a reference.
- Context menu primary action: on macOS unchanged except references use `showDetails`. On iOS when `usesInspector && !editMode.isEditing`, use the `contextMenu(forSelectionType:menu:)` overload with no primary action (factor the menu into a `@ViewBuilder func menu(_ items:)`), so a tap selects; else keep the primary action. Since a tap then selects a scan instead of reviewing it, on iOS add `.onChange(of: selection)` that, when usesInspector, not editing, and the selection is exactly one `.pendingScan`, calls `review(scan)` and clears the selection.
- `.onChange(of: usesInspector) { _, available in if !available { selection.removeAll() } }` (iOS-relevant; harmless on Mac).
- The existing `onChange(of: foods.map(\.persistentModelID))` already drops deleted foods from the selection.

No HealthCore logic is added, so no unit test; the UI test task covers behaviour.
</details>
