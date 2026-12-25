---
id: 2
group: "recipe-editor"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 6
complexity_notes: "One view file (RecipeEditor.swift with IngredientPicker) but several behaviours and UI test helpers shared by four test classes; kept together because the order, footers and picker loop change the same helpers."
execution_profile: "standard-implementation"
---
# Recipe editor: name first, one serving, reasons in view, picker loop

## Objective
Make the recipe editor quicker (finding B14): section order, a new recipe at 1 serving, each Save-blocking reason next to its field, and several ingredients added in one trip through the picker.

## Skills Required
SwiftUI (iOS and macOS sheets, NavigationStack paths) and XCUITest.

## Acceptance Criteria
- [x] Order: import notice (imports), Name/Servings/Cooked Weight, Needs a Food (imports), Ingredients, Nutrition per Serving, Photo and Rating, Method, Source, on both platforms.
- [x] Servings starts at 1 only when `recipe`, `imported` and `start` are all `nil`.
- [x] `canSave` comes from `RecipeSaveCheck`. The missing-servings sentence ("Enter how many servings this recipe makes.", id `recipe-needs-servings`) is the Servings section's footer; a missing name footer shows once an ingredient exists; an invalid cooked weight shows in place; the Nutrition section no longer carries the servings hint. Disabled Save's `accessibilityHint` is the first reason's sentence.
- [x] After a new ingredient's amount, the editor returns to the picker (`path.removeLast()`); the picker has Done (back to the editor), clears its search after an add, and checkmarks foods already in the recipe (reference foods by reference ID). Resolve and edit-amount routes still return to the editor.
- [x] Picker rows show the brand under the name when present.
- [x] RecipeTests, MealRecipeTests and RecipeImportTests helpers updated; a gate test asserts the order, the default 1, the servings footer when cleared, and two ingredients added through one picker visit with Done, on iOS and macOS. An evidence test (`testEvidence…`, one launch, `setAppearance(_:in:)`) screenshots the new recipe, the servings footer state and the picker with checkmarks and a brand (Cheerios), plus the editor at an accessibility text size.
- [x] `scripts/mac-vm/run.sh build` is warning-free and `run.sh ios --changed` / `macos --changed` pass (or exit 75: then CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Foods/RecipeEditor.swift` (editor, `IngredientPicker`), UI tests in `HealthTrackerUITests/RecipeTests.swift`, `MealRecipeTests.swift`, `RecipeImportTests.swift`. Text per `docs/ui-text.md`.

## Input Dependencies
Task 1's `RecipeSaveCheck`.

## Output Artifacts
The reordered editor and picker loop that task 3 builds the unmatched-lines changes on.

## Implementation Notes
<details>

- Move `photoSection` below `nutritionSection` in `body`; keep `RecipeImportNoticeSection` first and the unmatched section between details and ingredients.
- `init`: `_servings = State(initialValue: recipe?.recipeServings ?? imported?.servings ?? start?.servings ?? (recipe == nil && imported == nil && start == nil ? 1 : nil))`.
- Build `RecipeSaveCheck` from `name.trimmed.isEmpty`, `calculation.problems`, `photosLoad != nil`, `review.unmatched.count`, `RecipeLink.parse(sourceLink) == .invalid`. Map reasons to localised sentences in the app (one `String(localized:)` each). Existing strings: servings "Enter how many servings this recipe makes."; name "Give the recipe a name." style (check ui-text rules); cooked weight "Enter the finished dish's weight in grams, or leave it empty."
- `detailsSection` footer: the servings sentence when `.servings` is a reason, else today's explanation. Name footer only when `!ingredients.isEmpty`.
- `.newAmount` / `.newReferenceAmount`: `ingredients.append(...)`; `path.removeLast()`. Pass the picker `addedFoodIDs: Set<PersistentIdentifier>` and `addedReferenceIDs: Set<String>` from `ingredients` (`draft.liveFood?.persistentModelID`, `draft.reference?.id`), and an `onDone` closure (`path.removeAll()`). Clear `searchText` in the picker when its add callback fires (e.g. on `onAppear` after returning, or via a binding/counter passed in).
- Done: `ToolbarItem(placement: .confirmationAction) { Button("Done") { onDone() } }` with id `ingredient-picker-done`; if the macOS test shows it doesn't appear, use `.primaryAction` (plan clarification).
- `foodRow`: add `if let brand = food.brand { Text(brand).font(.subheadline).foregroundStyle(.secondary) }` as in `FoodsView`'s `FoodRow`, and a checkmark `Image(systemName: "checkmark")` with accessibility value "Added".
- UI tests: `addIngredient` helper must press Done (or check the picker stays) after `entry-save`; remove the "photo section comes first … above: true" scrolling where no longer needed. Map entries already cover `HealthTracker/Foods/`.
- On macOS, verify `path.removeLast()` in the sheet leaves the picker visible between adds (risk in plan).

Test philosophy (copy for test work): write a few tests, mostly integration. Test critical user workflows and edge cases; don't test framework behaviour or obvious code. Combine related scenarios in one test.
</details>
