---
id: 4
group: "app"
dependencies: [1, 2, 3]
status: "in-progress"
created: 2026-12-06
skills:
  - swiftui
  - macos-commands
complexity_score: 6
complexity_notes: "Touches the recipe editor, the Log's two menus, the Mac Food menu and the scan service stub, but each change is small and follows existing patterns (Log Meal Again, Copy Meal, recipe import's editor entry)."
execution_profile: "demanding"
---
# App: Save as Recipe… from a meal, with the pre-filled editor and name suggestion

## Objective
Wire the feature into the app: the recipe editor's starting content (no import review), the on-device name suggestion while the name is untouched, Save as Recipe… in the meal's three-dot menu and the Log's selection menu, Food > Save Meal as Recipe… (⌥⇧⌘R) on the Mac, and a stubbed suggester for UI tests.

## Skills Required
SwiftUI (sheets, menus, focus and text selection), macOS `Commands`.

## Acceptance Criteria
- [ ] `RecipeEditor(recipe:imported:start:undoManager:)` gains `start: RecipeStart? = nil` (a small app struct: `name`, `servings`, `ingredients: [RecipeIngredientDraft]`, `suggestingFrom foodNames: [String]`). It fills name, servings (1) and ingredients directly, leaves `review` empty (`RecipeImportReview.start(nil)`), focuses the name field and selects its whole text. Photo, rating, method, source, cooked weight stay empty. Existing callers compile unchanged.
- [ ] With a `start`, a `.task` calls `RecipeNamer.suggestName(for:models: LabelScanService.scanModels())` and sets `name` to `RecipeNameSuggestion.replacement(for:current:defaultName:)` when non-nil (re-selecting the text). Cancelled when the editor closes (SwiftUI `.task`), never blocks typing or Save, shows nothing on failure.
- [ ] `MealSection.header`'s menu: "Save as Recipe…" (system image `book.pages` or similar, `accessibilityIdentifier("meal-save-as-recipe")`) after Copy Meal, for the whole meal; shown only when the meal has entries.
- [ ] `DayMealsList.menu(_:)`: "Save as Recipe…" (`accessibilityIdentifier("log-save-as-recipe")`) when the items are one saved meal header (whole meal) or entries (plus at most their own meal's header, which means whole meal) all in one meal; present but disabled when the chosen entries span meals. Not added to `MealSection.entryRow`'s single-row `.contextMenu`.
- [ ] `LogSelectionActions` gains `saveAsRecipe: (() -> Void)?`, built in `LogView.selectionActions` from `selectedMeal` (whole meal when its header is selected, else `selectedEntries`); `nil` when the selection spans meals or has no entries. `FoodCommands` adds "Save Meal as Recipe…" with `.keyboardShortcut("r", modifiers: [.command, .option, .shift])`, disabled when `nil`. `grep -rn keyboardShortcut HealthTracker` shows no clash.
- [ ] `LogView` presents the editor through its single `sheet` (`LogSheet.saveAsRecipe(RecipeStart)` with a UUID-based ID), passing the window's `undoManager`; Save goes through the editor's existing `RecipeStore.save` path in `modelContext.edit(undoManager:)`; Cancel saves nothing; the meal is untouched.
- [ ] Default name: `MealRecipeName.defaultName(note: meal.note, mealType: meal.mealType, date: meal.timestamp, timeZone: meal.timeZone)`; ingredients: HealthStore's `drafts(from:)` of the chosen entries; suggestion input: the drafts' `label.name`s (deleted ones without "(deleted)").
- [ ] `LabelScanService.scanModels()` stub model gets a stub `RecipeNameSuggester` returning "Peanut Butter Toast Plate" (or similar fixed name), after a delay read from the launch argument `-stub-recipe-name-delay <seconds>` (default 0). The real PCC model gets no suggester.
- [ ] `scripts/mac-vm/run.sh build` passes (macOS and iPhone, no warnings). Report the result; exit 75 = no VM free.

## Technical Requirements
Files: `HealthTracker/Foods/RecipeEditor.swift`, `HealthTracker/Log/LogView.swift`, `HealthTracker/Log/QuickLogCommands.swift`, `HealthTracker/Scanning/LabelScanService.swift`, a new `HealthTracker/Foods/RecipeStart.swift` (or put `RecipeStart` in RecipeEditor.swift). If a new file is added, `project.yml` uses folder sources so no project edit is needed (check). App code can't build on Linux: only the Mac VM (`scripts/mac-vm/run.sh build`, `docs/mac-vm.md`) or CI. Never run `osascript` on a guest.

## Input Dependencies
Task 1 (`MealRecipeName`, `RecipeNameSuggestion`), task 2 (`RecipeNameSuggester`, `ScanModel.recipeNameSuggester`, `RecipeNamer`), task 3 (`RecipeIngredientDraft(entry:)`, `drafts(from:)`).

## Output Artifacts
The working feature and accessibility identifiers `meal-save-as-recipe`, `log-save-as-recipe`, `recipe-name` (existing), for the UI tests in task 5.

## Implementation Notes
<details>
<summary>Details</summary>

- Read CLAUDE.md first, especially: recipes only through `RecipeStore`; never auto-save AI output; Mac-assed (menu command + shortcut + undo + multiple windows); toolbar/menus that present sheets must be read in the body (`.observes(sheet == nil)` is already on LogView); #194: never hand SwiftUI a freshly built `Binding(get:set:)` that becomes a focused value or inspector binding.
- Text selection: SwiftUI's `TextField("Name", text: $name, selection: $nameSelection)` with `@State private var nameSelection: TextSelection?` and `@FocusState`. On appear (only when `start != nil`), focus the field and set `nameSelection = TextSelection(range: name.startIndex..<name.endIndex)`. After a suggestion replaces the name, re-set the selection to the new string's range.
- Keep the suggestion's "default" as the `start.name` captured at open; `replacement(for:current:defaultName:)` returns nil once the user typed.
- In `menu(_:)`, the chosen set can be: entries only; one meal header; header + entries. Resolve meals with `Meal.withID` / `entry.meal`. Compute `entries` for the recipe: whole `meal.sortedEntries` if a saved header is among the items, else the chosen entries. If the involved meals (headers + entries' meals) are more than one → disabled item. Empty-meal headers (`.meal(.empty)`) → no item.
- `LogActions` gets `saveAsRecipe: (Meal, [FoodEntry]) -> Void` which builds the `RecipeStart` and sets `sheet = .saveAsRecipe(start)` (present directly; the inspector doesn't apply).
- Food menu: put the new item after "Log Meal Again Today" (before the first Divider), title "Save Meal as Recipe…".
- Stub suggester: a private struct in `LabelScanService.swift` (or `RecipeImportSamples.swift`) conforming to `RecipeNameSuggester`; delay via `UserDefaults.standard.double(forKey: "stub-recipe-name-delay")` and `try await Task.sleep(for: .seconds(delay))`.
- macOS sheet frame and toolbar are already handled by the editor.
- After the build passes, optionally smoke-test by running nothing else: UI tests are task 5.
</details>
