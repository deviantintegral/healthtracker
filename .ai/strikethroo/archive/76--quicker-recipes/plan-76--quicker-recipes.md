---
id: 76
summary: "Make recipes quicker to build: name first, one serving by default, Save's blocking reason in view, add several ingredients in one trip, one-tap suggestions for imported lines, and a shared recipe the user already has offers to open theirs"
created: 2026-12-16
---

# Plan: Quicker Recipes

## Original Work Order

> Write Strikethroo plan 76, "Quicker recipes", from findings B14, B15, B16 (findings-B-foods.md). Coordinator: new empty recipe defaults to 1 serving; name first; Save's blocking reason visible; faster ingredient adding; imported recipes still can't save with unmatched lines but resolving gets quick (suggestions depend on plan 67's ranking — dependency); importing a shared recipe the user already has offers to open the existing one instead of silently duplicating (check CLAUDE.md shared-recipe rules: recipes are always added new — if that conflicts, add an "Open — needs user" row). Recipe writes only through RecipeStore.

(Coordinator, 2026-12-16, from the UX review's triage. The findings are quoted in Background.)

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Should a new empty recipe start with servings filled in? | **Coordinator** (triage B14): yes, 1 serving, so Save works and nutrition shows as soon as the first ingredient is added. Only New Recipe (no import, not Save as Recipe… from a meal). An import without a yield keeps servings empty, as its notice already asks the user to enter them; Save as Recipe… keeps the meal's own value. |
| In what order does the editor show its sections? | **Coordinator** (reviewer's order): the import notice (imports only), then Name, Servings and Cooked Weight, then Needs a Food (imports only), Ingredients, Nutrition per Serving, then Photo and Rating, Method, Source. |
| How is the reason Save is disabled made visible? | **Coordinator**: each reason shows where it's fixed, in view of the field: missing or invalid servings as the Servings section's footer (moved from the Nutrition section), a missing name as a footer once the recipe has an ingredient, an invalid cooked weight beside it. The other reasons already show in place (Needs a Food footer, invalid link footer, a can't-convert ingredient row). The disabled Save also carries the first reason as its VoiceOver hint. Which reason comes first is a HealthCore rule (`RecipeSaveCheck`), so it is tested on Linux. Save stays disabled; tapping a disabled Save to be told why is not a SwiftUI pattern. |
| How does adding several ingredients get faster? | **Coordinator** (reviewer's fix): after an ingredient's amount, the editor goes back one step, to the picker, instead of all the way to the editor. The picker gets a Done button that returns to the editor, clears its search after each add, and marks foods already in the recipe with a checkmark so the user sees each add landed. Its rows show the brand under the name, as Foods does. Resolving one imported line still returns to the editor, where the next line's suggestion is. |
| Can an imported recipe be saved with lines still unmatched? | **Coordinator** (triage B15): no. Leaving them out would make nutrition silently low. Resolving gets quick instead. |
| What makes resolving quick? | **Coordinator** (reviewer's fix): each unmatched line offers its best candidate as a one-tap "Use …" button. If the line's amount fits that food, one tap adds it; otherwise the tap opens the amount for that food. Choose Food… still opens the picker. The section header gets Remove All (with a confirmation naming how many lines go). |
| How is the suggestion picked? | **Coordinator**: a HealthCore rule (`IngredientMatcher.suggestion`) over the candidates the import already gathers (the user's foods, then up to 20 reference foods from `ReferenceCatalogue.search`): exact name matches first, then names that contain every food word, ordered by today's rank (own foods first, then the region's source), then the catalogue's own order. It never returns a food whose name shares no food word with the line. Plan 67 improves the catalogue's order (fluid milk before condensed milk) and so the suggestions, without changes here. |
| Are lines the model was unsure of suggested too? | **Coordinator**: yes. A suggestion is never applied without the user's tap, so "never auto-save AI output" holds; the matcher still never resolves them on its own. |
| What happens to lines with no amount ("Salt and pepper, to taste")? | **Coordinator** (reviewer's fix): they leave Needs a Food and are added to the end of Method as one line ("Also: salt and pepper, to taste; …"), and the import notice says so. They add nothing measurable, so they'd otherwise only block Save. Which lines count is a HealthCore rule (parsed with no quantity); the sentence is the app's, localised. Before Save, the user can still delete the text or add the ingredient. |
| Does offering to open an existing recipe conflict with "recipes are always added new"? | **Coordinator**: no. The rule is about what Import writes: it never reuses or overwrites a recipe. Offering Open Your Recipe instead of importing writes nothing, and Import still adds a new recipe. So no "Open — needs user" row. Replacing the user's recipe with the file's would conflict, and is out of scope. |
| How is "already have it" detected, and what does Open do? | **Coordinator**: by name, as today (`nameInUse`: case and surrounding spaces ignored); the file carries no identity to compare. The plan returns the user's oldest recipe with that name. Open Your Recipe closes the review without importing and opens that recipe as a tap on its row in Foods does (after plan 75, its detail; before, its editor), selecting it. |
| Can the imported recipe be renamed in the review? | **Coordinator** (reviewer's fix): yes, the shared recipe's name becomes an editable field. When the name is in use it is pre-filled with the next free name ("Tomato lentil soup 2", a HealthCore rule), so two recipes are told apart in Foods. Import is disabled while the name is blank. Nested recipes in the file keep their names (they keep the existing "You already have…" line). |
| Mac menu commands and shortcuts for the new buttons? | **Coordinator**: none. They are controls inside the recipe editor and import review sheets, which have no menu commands today (Add Ingredient, Choose Food…, Remove have none); the sheets themselves are reached by File menu commands with shortcuts. The picker's Done is the sheet's own navigation. |
| Undo? | **Coordinator**: unchanged. The editor writes nothing until Save, one undoable `RecipeStore.save` in `ModelContext.edit(undoManager:_:)`; the shared import stays one undoable change through `RecipeShareImporter.importRecipe`. |
| Is backwards compatibility needed? | **Coordinator**: no. No schema, backup or shared-file format change. `RecipeShareImporter.importRecipe` gains an optional name; `PlannedRecipe` gains the existing recipe. |
| Does the "No method was found" notice still show when only no-amount lines were added to Method? | **Auto-resolved** (refinement): yes. `RecipeImportService.notice` keys it on the import's own `recipe.method == nil`, which the moved lines don't change; the moved lines get their own sentence. |
| Can a suggestion point at a food deleted (perhaps in another window) after the import ran? | **Auto-resolved** (refinement): it must not be used. The section shows a suggestion only while its `Food` is live (`modelContext != nil && !isDeleted`, the check `RecipeShareImporter.isLive` uses); otherwise the line offers Choose Food… only. Reference suggestions are copied at Save through `ReferenceFoodStore`, as today. |
| Can a suggestion make the recipe contain itself? | **Auto-resolved** (refinement): no. Imports start a new recipe and take candidates from `RecipeStore.candidates(for: nil, …)`, so no candidate contains it. |
| Where does the picker's Done go on macOS, where the sheet's Save already sits in the bottom bar? | **Assumption** (refinement): `.confirmationAction` in the pushed picker, as on iOS. If the macOS UI test shows it doesn't appear or clashes with Save, use `.primaryAction`. The test asserts Done returns to the editor on both platforms. |
| If the user types another name already in use into the shared review's name field? | **Assumption** (refinement): allowed. The user chose it, and Import always adds a new recipe. The "You already have…" row and Open Your Recipe follow the file's name, which is what the user might already have. |
| Does the default 1 serving count as an unsaved change? | **Assumption** (refinement): no. It is the new recipe's starting value. Plan 72's discard check compares against the editor's starting state, so a new recipe with only the default is unchanged; noted for 72. |

## Executive Summary

Building a recipe costs too many taps (UX findings B14, B15, B16). New Recipe opens on Photo and Rating, before the name. Save stays grey after ingredients are added because servings is empty, and the reason sits at the bottom of the form under Nutrition. Each ingredient is a round trip: Add Ingredient, pick, amount, back to the editor. An imported recipe blocks Save until every unmatched line has a food, "Salt and pepper, to taste" included, and each line means searching from scratch. Importing a shared recipe the user already has says so, then adds a second one with the same name.

This plan reorders the editor (name first), starts a new recipe at 1 serving, and shows each reason Save is disabled next to the field that fixes it. After an ingredient's amount the editor returns to the picker, so several ingredients go in one trip, with Done to finish. Unmatched imported lines get a one-tap suggestion and Remove All, and lines without an amount move into the method. The shared recipe review lets the user open the recipe they already have, or import under an editable name that doesn't clash.

The rules (which reason blocks Save, which candidate to suggest, which lines have no amount, the next free name) go in HealthCore and are tested on Linux. Recipes are still written only through `RecipeStore`, and imports still always add a new recipe.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| New Recipe opens on Photo and Rating; Name is second | Name, Servings and Cooked Weight first; Photo and Rating after Nutrition | B14: the name is what the user types first |
| Servings starts empty, so Save stays disabled after ingredients | A new empty recipe starts at 1 serving | B14, triage decision |
| "Enter how many servings this recipe makes." is in the Nutrition section | It is the Servings section's footer; a missing name and an invalid cooked weight show in place too; Save's VoiceOver hint gives the first reason | Save's blocking reason visible |
| After an amount, `path.removeAll()` returns to the editor | Returns to the picker; Done returns to the editor; added foods show a checkmark; search clears | Faster ingredient adding |
| Picker rows show name and energy | Name, brand (when there is one) and energy, as Foods | B14: tell brands apart |
| Unmatched lines offer only the picker (search pre-filled) and Remove | Each offers "Use <food>" (one tap when the amount fits), Choose Food…, Remove; Remove All in the header | B15: resolving is quick |
| "Salt and pepper, to taste" needs a food before Save | Lines with no amount go to the end of Method, and the notice says so | B15 |
| Unmatched lines still block Save | Unchanged | Triage: nutrition would be silently low |
| Shared import: "You already have a recipe named X." then adds a second X | The review offers Open Your Recipe; the name is editable and pre-filled "X 2" when X is taken; Import still adds new | B16 and the coordinator's ask, within "recipes are always added new" |

### Background

Findings (`coordinator/ux-review/findings-B-foods.md`), verified against `origin/main` a40ac8c:

- **B14** (Medium): New Recipe opens on Photo and Rating; Save stays grey with the reason under Nutrition; each ingredient is a round trip. Verified: `HealthTracker/Foods/RecipeEditor.swift` `body` puts `photoSection` before `detailsSection`; `canSave` needs `calculation.isValid`, which fails with `.invalidServings` while servings is `nil`; the hint (`recipe-needs-servings`) is in `nutritionSection`; `.newAmount` and `.newReferenceAmount` call `path.removeAll()`. `IngredientPicker.foodRow` shows only name and energy.
- **B15** (Medium): an imported recipe can't be saved until every line is resolved or removed. Verified: `canSave` requires `review.unmatched.isEmpty`; `UnmatchedIngredientsSection` (`HealthTracker/RecipeImport/RecipeImportReview.swift`) offers the picker and Remove only. `RecipeImportService.makeImport` already gathers candidates per line (own foods plus 20 reference foods) and asks `IngredientMatcher.match`, which resolves a line only when exactly one exact match of the best rank exists and the amount fits; otherwise the candidates are discarded. `IngredientLineParser` gives "Salt and pepper, to taste" a `nil` quantity, and `match` never resolves a line without one.
- **B16** (Low-Med): verified: `RecipeShareImporter.plan` sets `PlannedRecipe.nameInUse` by comparing names, and `RecipeImportReviewSheet.recipes` shows "You already have a recipe named …" with no action; `write` saves the file's name through `RecipeStore.save(nil, …)`.

No finding was dropped.

Related plans (triage plan map):

- **Plan 67** (search ranking, implementing): reorders `ReferenceCatalogue.search`. Recipe import's matching already calls it, so suggestions improve with it. This plan depends on 67 for suggestion quality only; it builds and tests without it, and its HealthCore tests use their own candidates, not the bundled order.
- **Plan 68** (servings & units, implementing) changes `AmountForm`. This plan uses `AmountForm` as it is and only changes where navigation goes after it.
- **Plan 72** (undo & unsaved changes) adds a discard confirmation to the recipe editor and import forms (D2). This plan doesn't touch Cancel or dismissal.
- **Plan 73** (food form) adds Previous and Next to `NumberField`'s keyboard. Servings and Cooked Weight get them for free; no overlap.
- **Plan 75** (Foods screen & detail) makes opening a food show its detail on iPhone. Open Your Recipe calls the same open path as a row tap, so it inherits 75's behaviour whichever lands first.

## Architectural Approach

```mermaid
flowchart TD
    subgraph HealthCore
      SC[RecipeSaveCheck: first reason Save is blocked]
      SG[IngredientMatcher.suggestion: best candidate + amount if it fits]
      UM[Lines with no amount]
      UN[RecipeNames.nextFree: 'X 2']
    end
    subgraph App
      ED[RecipeEditor: order, 1 serving, footers, picker loop]
      UI[UnmatchedIngredientsSection: Use, Choose Food…, Remove, Remove All]
      SV[RecipeImportService.makeImport: suggestion per line, no-amount lines to Method]
      RV[RecipeImportReviewSheet: editable name, Open Your Recipe]
    end
    subgraph HealthStore
      PL[RecipeShareImporter.plan: existing recipe]
      IM[RecipeShareImporter.importRecipe name:]
      RS[RecipeStore.save]
    end
    SC --> ED
    SG --> SV --> UI --> ED
    UM --> SV
    UN --> RV
    PL --> RV
    RV --> IM --> RS
    ED --> RS
```

### HealthCore rules

**Objective**: Every decision is tested on Linux; the views only draw it.

- `RecipeSaveCheck` (in `Recipes/`): takes whether the name is blank, the `RecipeCalculation`'s problems, whether a photo is loading, the count of unmatched lines and whether the link is invalid, and returns the reasons in a fixed order (name, servings, cooked weight, ingredients, unmatched lines, can't-convert amounts, link, photo loading) plus `canSave`. The editor's `canSave` uses it, so the rule and the button can't drift. No user-facing text in HealthCore: the app maps each reason to its sentence.
- `IngredientMatcher.suggestion(for:candidates:)`: the best candidate for a line the matcher didn't resolve, and the line's amount for it when `amount(for:basis:servingSizes:)` fits. Exact matches (the existing comparison, descriptors stripped as in `match`) beat names containing every food word; within a tier, lower `rank` wins, then the candidates' given order. `nil` when no candidate shares the line's food words. Works for uncertain lines and lines without a quantity (amount then `nil`), though the editor only shows suggestions for lines that stay in Needs a Food.
- Lines with no amount: a small function (beside `IngredientMatcher`) that says a parsed line has no quantity, so the import moves it to Method. Kept explicit so the rule is named and tested ("Salt and pepper, to taste", "Oil for frying" move; "1 onion" stays).
- `RecipeNames.nextFree(_:existing:)` (in `Recipes/`): the name itself when free, else the name followed by the lowest number from 2 that is free, comparing as `nameInUse` does (case and surrounding spaces ignored).

### Recipe editor

**Objective**: Name first, a recipe that can save from its first ingredient, reasons in view, and ingredients added in one trip.

- Section order as in Clarifications. The photo section moves below Nutrition on both platforms; UI tests that scroll up to Servings because "the photo section comes first" are updated.
- `init`: servings is 1 when `recipe`, `imported` and `start` are all `nil`.
- Footers from `RecipeSaveCheck`: Servings' footer becomes the missing-servings sentence when that reason applies (otherwise today's explanation); a missing name shows only once there is at least one ingredient or resolved line, so a fresh form doesn't open on a warning. The Nutrition section shows nutrition, or "Nutrition per serving appears here as you add ingredients." It no longer carries the servings hint. Save's `accessibilityHint` is the first reason's sentence while disabled.
- Picker loop: `.newAmount` and `.newReferenceAmount` append the ingredient and pop only the amount (`path.removeLast()`), returning to the picker. `IngredientPicker` gains a Done toolbar button (`.confirmationAction` placement, returns to the editor), a set of food IDs already in the recipe for a checkmark (reference foods by reference ID), and clears its search after an add. The resolve routes (`.resolveAmount`, `.resolveReferenceAmount`) and `.editAmount` still return to the editor.
- Picker rows: brand under the name when present, then energy, combined for VoiceOver.

### Imported lines

**Objective**: Each unmatched line resolves in one tap when the suggestion is right, and lines that add nothing measurable stop blocking Save.

- `RecipeImportService.makeImport` keeps each unmatched line's suggestion: `UnmatchedIngredient` gains a suggestion (the user's `Food` or a `ReferenceFood`, and the amount if it fits). It moves lines with no amount out of the rows into a list the editor appends to Method, and the notice gains one sentence for them (one sentence for one line, another for several, per ui-text rule 14). The unmatched count in the notice counts only the lines left.
- `UnmatchedIngredientsSection`: per line, the line text, a "Use <food name>" button (with the amount when known), Choose Food… and the Remove icon. A suggestion of the user's food shows only while that food is live (see Plan Clarifications). With an amount, Use calls `review.resolve` with a `RecipeIngredientDraft` (a reference food is copied at Save, as today); without one it opens the existing `.resolveAmount` / `.resolveReferenceAmount` route. The header has Remove All, which asks "Remove N lines that need a food?" with "Remove Lines". Footer text updated for the new actions.
- Unmatched lines still block Save (`RecipeSaveCheck`).

### Shared recipe review

**Objective**: A recipe the user already has is one tap from opening, and an import can't silently create a confusing duplicate name.

- HealthStore: `PlannedRecipe` gains the user's oldest recipe with the same name (`nameInUse` stays, derived from it). `importRecipe(_:usingSuggestions:name:in:undoManager:)` takes an optional name for the shared (root) recipe, passed to `RecipeStore.save`; `nil` keeps the file's. Still one edit, still always a new recipe.
- `RecipeImportReviewSheet`: the summary's name becomes a labelled text field, pre-filled with `RecipeNames.nextFree` against the user's recipe names. When the file's name is in use, a row says "You already have a recipe named X." with Open Your Recipe, which dismisses the review without importing and calls a new `openExisting` callback. Import is disabled while the name is blank. Nested recipe rows keep today's line.
- `FoodsView`: the review's caller handles `openExisting` by closing the sheet and opening that recipe as a row tap does (select it, then the same open path), on iOS and macOS.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Popping one route inside a sheet's NavigationStack on macOS**: `path.removeLast()` may leave a stale view or animate oddly in a Mac sheet.
    - **Mitigation**: the macOS UI test adds two ingredients in a row through the picker and asserts the picker is shown between them and the editor after Done.
- **Swapping the import review sheet for the opened recipe's sheet**: on macOS one sheet replacing another in the same `sheet(item:)` can fail to present.
    - **Mitigation**: reuse the existing pattern (`self.sheet = nil` then the open path, as `onChoose` does for scans); the UI test opens an existing recipe from the review on both platforms.
- **A wrong suggestion one tap away**: a poor top candidate could be added carelessly.
    - **Mitigation**: the button names the food and the amount, the matched ingredient shows "From …" as today, nothing saves until Save, and suggestions need a shared food word. Plan 67 improves the order.
</details>

<details>
<summary>Implementation Risks</summary>

- **Many UI tests assume the old order and navigation**: RecipeTests, RecipeImportTests, MealRecipeTests and RecipeSharingTests scroll to Servings "above" the photo section and expect the editor after each amount.
    - **Mitigation**: update their helpers (`addIngredient`, `openNewRecipe`) once; the tests run in the PR through the `HealthTracker/Foods/`, `RecipeImport/` and `Sharing/` map entries.
- **Overlap with plans 72, 73, 75 on the same files**: merge conflicts in `RecipeEditor` and `FoodsView`.
    - **Mitigation**: no shared concerns (72: Cancel; 73: NumberField; 75: the open path, which this plan calls rather than changes). Rebase on whichever lands first.
</details>

## Success Criteria

### Primary Success Criteria

1. New Recipe shows Name first and Servings 1; typing a name and adding one ingredient enables Save and shows nutrition per serving with no other input.
2. Clearing Servings shows "Enter how many servings this recipe makes." under the Servings field and disables Save; the disabled Save's VoiceOver hint gives the same reason.
3. Three ingredients can be added in one visit to the picker (pick, amount, pick, amount, pick, amount, Done), with checkmarks on the added foods and their brands visible.
4. Importing the sample lentil soup page: "Salt and pepper, to taste" is at the end of Method, not in Needs a Food; each remaining unmatched line shows a "Use …" suggestion; one tap on a suggestion with a fitting amount adds the ingredient; Remove All (after confirming) clears the rest; then Save is enabled. Save is never enabled while a line is unmatched.
5. Importing a shared recipe whose name the user already has shows Open Your Recipe (which opens the existing recipe and writes nothing) and a name field pre-filled "<name> 2"; Import adds a new recipe with the edited name in one undoable change.
6. `swift test` in `Packages/HealthCore` passes on Linux with tests for `RecipeSaveCheck`, `IngredientMatcher.suggestion`, the no-amount rule and `RecipeNames.nextFree`; HealthStore tests cover the existing recipe in the plan and the name override.
7. CI passes with no build warnings, and the PR carries the screenshots and video listed in Self Validation, meeting POST_EXECUTION.md's Demo Readiness checklist.

## Self Validation

1. Run `cd Packages/HealthCore && swift test` in the Linux VM; confirm the new tests run and pass.
2. Run `scripts/mac-vm/run.sh packages` (HealthStore tests, including the importer's), then `scripts/mac-vm/run.sh build`, then `scripts/mac-vm/run.sh ios --changed --evidence` and `scripts/mac-vm/run.sh macos --changed --evidence`. Exit status 75 means no VM: push and rely on CI.
3. UI tests (gate tests, iOS and macOS) assert: Name is above Servings and the photo section below Nutrition; Servings is "1" on New Recipe; the servings footer appears when cleared; the picker loop adds two ingredients with Done; an import's suggestion one-tap resolve, Remove All with its confirmation, the to-taste line in Method, Save enabled only after; the shared review's Open Your Recipe opening the existing recipe (no second recipe in Foods) and Import with the pre-filled "… 2" name, then Undo removing it.
4. Evidence tests (`testEvidence…`, launched once per seed, light then dark with `setAppearance(_:in:)`) take screenshots on iOS and macOS of: New Recipe (empty, Name first, 1 serving); the servings footer state; the picker with checkmarks and brands; an import with suggestions (and Needs a Food after one is used); the Remove All confirmation; Method with the moved line; the shared review with a name in use; the same at an accessibility text size for the editor and the unmatched section (`-UIPreferredContentSizeCategoryName`). Seed: `-seed-recipes` and the stubbed lentil soup import (`RecipeImportSamples`); the default seed's Cheerios (General Mills) shows a brand in the picker.
5. Record a video of the picker loop (three ingredients, Done) and of resolving an import (Use, Remove All, Save) on the iPhone Simulator, for the PR.
6. Once the code is final, add the `ui-evidence` label to the PR and re-run, so the iPad job and the changed screens' evidence run; remove it after. Embed the screenshots and videos per POST_EXECUTION.md's "Pull Request UI Evidence".
7. Demo Readiness states per screen: editor empty (new), editor with ingredients, editor blocked (no servings, no name), import with unmatched lines, import fully resolved, picker with search results and with no results, shared review with and without a name in use.
8. State in the PR body that real Apple Intelligence reads, a physical device and the plan 67 ranking's effect on real pages are unverified here.

## Documentation

- `README.md` "Recipes": a sentence that imported lines offer a suggested food, lines without an amount go to the method, and a shared recipe you already have can be opened instead of imported.
- `docs/ui-text.md` glossary: no new terms ("Use", "Remove", "Remove All" follow the existing Remove entry). Check every new string against its rules.
- `CLAUDE.md`: one addition to the Recipes bullet: the suggestion rule lives in `IngredientMatcher.suggestion` and the save reasons in `RecipeSaveCheck`, so views don't re-derive them. `docs/backup-format.md` is unchanged (no format change).
- `.github/scripts/ui-test-selection.sh`: no new folder, so no new map entry; confirm with `--check`.

## Resource Requirements

### Development Skills

SwiftUI navigation in sheets on iOS and macOS, Swift Testing in HealthCore, SwiftData tests in HealthStore, XCUITest.

### Technical Infrastructure

The Linux VM for HealthCore; the Mac VMs (`scripts/mac-vm/run.sh`) or CI for HealthStore, app builds and UI tests. No new dependency.

## Integration Strategy

Land after plan 67, so the suggestions use its ranking in the screenshots; the code doesn't depend on 67's API. Rebase over plans 72, 73 and 75 as they land; each touches different parts of the same files.

## Notes

- Out of scope: saving with unmatched lines left out, replacing an existing recipe from a shared file, matching a shared recipe to the user's by anything but its name, menu commands for controls inside the recipe sheets, and the discard confirmation (plan 72).
- 2026-12-16 (refinement): recorded the method notice, deleted-food suggestions, loop safety, the picker's Done on macOS, a taken name typed in the review, and the default serving's effect on plan 72's discard check; tied suggestions to live foods in Imported lines.
- Does this plan need to update documentation or AGENTS.md? Yes: README "Recipes" and the CLAUDE.md Recipes bullet, as listed above. There is no AGENTS.md.

### Change Log

- 2026-12-16: Created from the UX review's findings B14 to B16.
- 2026-12-24 (execution): Checked against today's code. Plans 67, 68, 72 and 73 have shipped, 75 hasn't. Plan 72's discard question compares the form with how it opened, so the default serving doesn't count as a change. `EditFoodSheet` (#405) hosts the recipe editor too. Merged #431, #432 and #433 while in progress, with #433's rules for editors whose model was deleted.
- 2026-12-24 (execution): Decided these gaps with the plan's intent:
  - A line moves to the method only when no word in it may be an amount. One with an amount the parser doesn't read ("Juice of a lemon", "Scant cup sugar", "Small onion, diced") stays under Needs a Food, so its nutrition isn't lost.
  - For a suggestion, the user's own "Lentils, cooked" counts as an exact name for "lentils", as a reference food's does. Otherwise "Lentils, flour" from the reference foods came first.
  - A suggestion whose amount is still to be entered reads "Use Garlic, raw…", by the ellipsis rule in `docs/ui-text.md`.
  - `RecipeSaveCheck` leaves out "no ingredients" while lines still need a food: resolving them adds the ingredients.
  - The picker's Done is the confirmation button on iOS. On macOS it's in the Cancel position, as in Add Food, so Escape presses it and Return in the search field doesn't. The picker for one imported line has no Done, because it goes back by itself.
  - The picker shows the brand before the energy on the same line ("General Mills · 100 kcal…"), as Foods' rows do, not on a line of its own.
  - Remove All shows only with two or more lines, and its question is presented outside the form (issue #56).
  - The import, not the editor, adds the "Also: …" line to the method, with the lines as written.
  - Open Your Recipe shows the recipe's details, as plan 75's Show Food does (`FoodsView.show`): pushed on iPhone, in the inspector on the Mac and iPad. It opened the editor until plan 75 (#442) was merged into this branch. It closes the review without asking, even if the name was edited.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 1: HealthCore recipe rules] --> 002[Task 2: Editor order, one serving, reasons, picker loop]
    001 --> 003[Task 3: Imported line suggestions]
    002 --> 003
    001 --> 004[Task 4: Shared review name and Open Your Recipe]
    002 --> 005[Task 5: Docs]
    003 --> 005
    004 --> 005
```

### ✅ Phase 1: HealthCore rules
**Parallel Tasks:**
- ✔️ Task 1: HealthCore rules for quicker recipes

### ✅ Phase 2: Editor and shared review
**Parallel Tasks:**
- ✔️ Task 2: Recipe editor: name first, one serving, reasons in view, picker loop (depends on: 1)
- ✔️ Task 4: Shared recipe review: editable name and Open Your Recipe (depends on: 1)

### ✅ Phase 3: Imported lines
**Parallel Tasks:**
- ✔️ Task 3: Imported lines: one-tap suggestions, Remove All, no-amount lines to Method (depends on: 1, 2)

### ✅ Phase 4: Documentation
**Parallel Tasks:**
- ✔️ Task 5: Document quicker recipes (depends on: 2, 3, 4)

### Post-phase Actions

After the last phase, run Self Validation, add the `ui-evidence` label and re-run once the code is final, and embed the evidence in the PR.

### Execution Summary
- Total Phases: 4
- Total Tasks: 5

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-25

### Results

The recipe editor opens on the name with 1 serving, says why Save is off, and keeps the ingredient picker open until Done. An imported line that needs a food offers a suggested one, Remove All clears the rest after asking, and lines with no amount go to the end of the method. A shared recipe's review has a name field and Open Your Recipe. The rules are in HealthCore (`RecipeSaveCheck`, `IngredientMatcher.suggestion` and `hasNoAmount`, `RecipeNames`). The docs are updated: `docs/guide/recipes.md`, `docs/ui-text.md` and `AGENTS.md` (which #429 split from README and CLAUDE.md). The PR (#437) lists what was tested and what wasn't.

### Code Review

- Review gate: skipped, `no-reviewer-candidate`. No certified review was made.
- Instead, one independent Opus agent reviewed the diff with the plan. That review is uncertified. It found one medium and five low problems, all acted on:
  - Lines with an amount the parser doesn't read ("Scant cup sugar") moved to the method. They now stay under Needs a Food.
  - A suggestion whose food was deleted meanwhile did nothing when pressed. It now opens the picker.
  - Choose Food's VoiceOver label now starts with the button's visible words.
  - The form's order is checked for every section, and a suggestion without an amount has a gate test.
  - README named a button wrongly.
- Left as is: undo of a shared import is UI-tested only on macOS, because the iPhone and iPad have no undo control for an import. HealthStore's tests cover the undo.

### Noteworthy Events

- With the bundled foods, "lentils" first suggested "Lentils, flour" instead of the user's own "Lentils, cooked". The UI test found it; the rule and a HealthCore test now cover it.
- `UndoTests.testDiscardChangesInTheFoodFormAndRecipeEditor` fails on the iPhone VM, in its food form part, which this plan doesn't change. It is known to fail there on `main` too.
- `MealRecipeTests.testTypedNameIsKept` failed once on the iPhone VM: its Previous Day tap was lost, so the Log stayed on today. It never reached the recipe editor, and it passed in the next two runs.

### Necessary follow-ups

- On the Mac, clicking into Servings doesn't select its number, so typing over the new default of 1 takes a double-click or Tab. Save as Recipe already worked this way.
- Suggestions from the reference foods can be poor guesses ("1 cup water" suggests a flavoured water). The button names the food, so nothing is added unseen.
