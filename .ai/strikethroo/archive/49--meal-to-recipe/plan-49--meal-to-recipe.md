---
id: 49
summary: "Add Save as Recipe… to a logged meal's menu (and to a selection of foods in one meal), opening the recipe editor pre-filled with those foods and amounts as ingredients and a name the on-device model may suggest; the meal is unchanged"
created: 2026-12-06
---

# Plan: Turn a Meal Into a Recipe

## Original Work Order

> **#116: Take a meal and turn it into a recipe**
>
> (No body and no comments.)

## Plan Clarifications

The plan was first written in autonomous mode, then refined with the user's answers on 2026-12-06. Rows marked **User (2026-12-06)** are the user's answers; every other row says where its answer came from.

| Question | Answer |
| --- | --- |
| Does the meal itself change? | **User (2026-12-06): no.** The meal keeps its entries as logged; the recipe is a new food the user can log next time. No Health data is touched. |
| With only some foods in a meal selected, what goes into the recipe? | **User (2026-12-06): only the selected foods.** Selecting a meal's header (or using the meal's three-dot menu) takes the whole meal. A selection spanning several meals disables the action. |
| What name does the editor start with? | **User (2026-12-06):** the meal's note if it has one, else the meal type and the meal's date ("Lunch, 6 Dec", locale-formatted), selected so typing replaces it. The same rule applies to a partial selection. |
| Should Apple Intelligence suggest the name? | **User (2026-12-06): yes, on-device only.** The editor opens at once with the default name above. Where the on-device Foundation Models model is available, it suggests a name from the foods ("Chicken Caesar Salad"), which replaces the default when it arrives, only if the user hasn't edited the name yet. Without Apple Intelligence, or on any failure, unusable answer or timeout, the default name stays. No network, and never the build-flagged Private Cloud Compute tier (CLAUDE.md's scanning network rule). It only pre-fills; the user saves ("Never auto-save AI output"). The model call lives in `Packages/LabelScanning` behind a protocol, next to `FoundationModelRecipeReader`; the rules (input, clean-up, length limit, fallback, when to replace) in HealthCore. |
| How many servings does it start with? | **User (2026-12-06): 1 serving** (the meal was one portion). No cooked weight. |
| What about an entry whose food was deleted? | **User (2026-12-06):** it stays as an ingredient with the entry's logged label (name, brand, basis, serving sizes, label nutrients, incomplete nutrients) and no food, shown as "Name (deleted)", as recipes already show deleted foods (README "Recipes"). It doesn't block Save. |
| Are repeated foods merged? | **User (2026-12-06): no.** Each entry is its own ingredient, as logged. The user can edit them. |
| Where does the action appear? | Assumption, following the Log's menus and the Mac-assed rule: "Save as Recipe…" in a saved meal's three-dot menu (every platform), and in the selection context menu `LogView.menu(_:)` where rows are selectable (iPad in regular width, Mac) when a meal header or entries in one meal are selected. Where rows can't be selected (iPhone, iPad in compact width) it is only in the meal's three-dot menu, not in a food's single-row context menu. Not on empty meals (no foods). On the Mac also Food > Save Meal as Recipe… (⌥⇧⌘R, unused today; the Food menu in `QuickLogCommands.swift` has ⇧⌘R and ⌥⌘R). |
| What does it open? | Auto-resolved from `RecipeEditor`: the same editor, pre-filled, with nothing saved until Save, through `RecipeStore.save`. Cancel saves nothing. The `imported:` parameter doesn't fit (a `RecipeImport` is text lines matched through `RecipeImportReview`), so the editor gains a separate starting-content value. |
| What if a food's label changed since it was logged? | Auto-resolved from CLAUDE.md's recipe rules: the recipe uses the food's current label (recipes are recalculated from foods), so its nutrition can differ from the meal's logged snapshot. An amount that no longer converts shows the editor's existing "Check amount". The editor's live summary shows the result before saving. |
| Can a logged recipe portion be an ingredient? | Auto-resolved from `RecipeGraph`: yes, as a nested recipe; it can't loop because the new recipe doesn't exist yet. |
| Where does the code live? | Auto-resolved from CLAUDE.md: the default name and name-suggestion rules in HealthCore (tested on Linux); the model call in LabelScanning (Apple-only, no UI frameworks); building `RecipeIngredientDraft`s from entries in HealthStore next to `RecipeIngredientDraft`; menus, the editor entry point and the suggestion's timing in the app. |
| Is backwards compatibility needed? | Auto-resolved: no stored data or format change. |
| Is the new recipe also a favourite or logged? | Assumption: no, it's saved like any new recipe (not asked for). |

## Executive Summary

A meal the user eats again, built from several foods, has to be rebuilt by hand as a recipe today. This plan adds Save as Recipe… to a logged meal's three-dot menu, to the Log's selection menu (whole meal, or only the selected foods of one meal), and to the Mac's Food menu. It opens the recipe editor pre-filled with those foods and amounts as ingredients, 1 serving, and a name from the meal's note or its type and date. Where Apple Intelligence is available, the on-device model then suggests a dish name from the foods, which replaces the default only if the user hasn't touched the name. The user adjusts it and saves; the recipe is then an ordinary food, logged in servings, and recalculated when its foods change.

The meal is unchanged (user answer), and nothing is saved until Save, through the existing `RecipeStore.save`, so it's one undoable change. The name rules are small HealthCore code; the model call sits in LabelScanning behind a stubbable protocol, like recipe import's reader; the drafts are built in HealthStore; the editor gains a starting-content value alongside its import path.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| A recipe is built ingredient by ingredient in the editor. | A logged meal's menu (or a selection of its foods) has Save as Recipe…, opening the editor with those foods as ingredients. | #116; user answers. |
| The recipe editor pre-fills only from an import (`imported: RecipeImport`, matched line by line). | It also starts from ready-made drafts (name, servings, ingredients) with no import review. | Reuses the editor instead of a new form. |
| The on-device model reads labels and imported recipes only. | It also suggests a recipe name from a list of food names, on-device, falling back to the default name. | User answer. |
| `RecipeIngredientDraft` has no initializer from a log entry. | `RecipeIngredientDraft(entry:)` gives the entry's food, or the entry's logged label when the food was deleted. | Deleted foods stay as "(deleted)" (user answer). |

### Background

- `RecipeEditor(recipe:imported:undoManager:)` (`HealthTracker/Foods/RecipeEditor.swift`) starts from `RecipeImportReview.start(imported)`; `canSave` waits for every unmatched import line. A meal's drafts must not go through that review.
- `RecipeIngredientDraft` and `IngredientSnapshot` are in HealthStore's `RecipeStore.swift`. `RecipeIngredientDraft(food:amount:)` covers a live food; the food-less cases today are `init(_ row: RecipeIngredient)` and `init(reference:amount:)`.
- `FoodEntry` keeps everything an `IngredientSnapshot` needs: `name`, `brand`, `snapshotBasis`, `snapshotServingSizes`, `labelNutrients` and its incomplete nutrients.
- `Meal.sortedEntries` orders entries by `createdAt`; `Meal.note` is optional.
- The meal's three-dot menu is `MealSection.header` in `LogView.swift` (Edit Meal…, Log Meal Again Today, Copy Meal, Delete Meal…); the selection context menu is `LogView.menu(_:)`. `LogView` already computes `selectedEntries` and `selectedMeal` (the one meal a selection is in) for the Food menu's `LogSelectionActions` and the Edit menu's Copy Meal.
- Foundation Models code lives in `Packages/LabelScanning` (`FoundationModelLabelReader`, `FoundationModelRecipeReader`), each behind a protocol (`LabelReader`, `RecipeReader`) carried by `ScanModel` with its `ModelTier` and availability. The app builds the models in `HealthTracker/Scanning/LabelScanService.swift`, and `-stub-label-scanner` swaps in stubs for UI tests (`RecipeImportSamples.StubRecipeReader`). A `.privateCloudCompute` tier exists only with `HEALTHTRACKER_PCC`.
- Plan 44 (refined 2026-12-06) adds Paste after Copy Meal in the three-dot menu and Copy, Cut and Paste to food context menus, and makes ⌘C on selected foods copy only those foods, matching this plan's partial-selection rule.

## Architectural Approach

```mermaid
flowchart LR
    M1[Meal three-dot menu: whole meal] --> B
    M2[Selection menu: meal header or foods in one meal] --> B
    M3[Mac Food menu ⌥⇧⌘R via LogSelectionActions] --> B
    B[HealthStore: RecipeIngredientDraft from entries] --> E[RecipeEditor with starting content]
    N[HealthCore: default name] --> E
    E -.->|food names, if available| AI[LabelScanning: on-device name suggester]
    AI -.->|cleaned by HealthCore; replaces name only if untouched| E
    E -->|Save| S[RecipeStore.save: one undoable change]
    E -->|Cancel| X[nothing saved]
```

### Default Name (HealthCore)

**Objective**: the default name, tested on Linux (Plan Clarifications, "What name").

A function that gives the name from a meal's note (trimmed; used when not empty), else its type name and day, date formatted for the locale without the year (with it when the meal isn't in the current year). Tests cover note, blank note, and two locales.

### Name Suggestion Rules (HealthCore)

**Objective**: everything about the suggestion except the model call, tested on Linux (Plan Clarifications, "Should Apple Intelligence suggest the name?").

- Input: the ingredients' food names in order (deleted ones included, without "(deleted)"), duplicates dropped, capped at a fixed count.
- Clean-up: trim whitespace, strip surrounding quotes and a trailing full stop, keep the first line, and reject an empty answer or one over a length limit (about 60 characters); a rejected answer means "no suggestion".
- Replacement: the suggestion is applied only while the name still equals the default it started with (the user hasn't edited it).
- The timeout (a few seconds), as a constant the app uses.

### Name Suggester (LabelScanning)

**Objective**: the model call, stubbable (Plan Clarifications, "Should Apple Intelligence suggest the name?").

- A `RecipeNameSuggester` protocol (`suggestName(for foods: [String]) async throws -> String?`) and a `FoundationModelRecipeNameSuggester` next to `FoundationModelRecipeReader`, using the on-device `SystemLanguageModel` only, with no tools and no network. No UI framework imports.
- `ScanModel` gains an optional `recipeNameSuggester`, set only for the `.onDevice` tier (never PCC). The stub model in `LabelScanService` gets a stub that returns a fixed name, so UI tests can see it applied.
- LabelScanning package tests cover the stubbed path; the real model is only exercised on an Apple Intelligence device.

### Drafts From Entries (HealthStore)

**Objective**: one place that maps entries to ingredients (Plan Clarifications, "deleted food", "repeated foods").

- `RecipeIngredientDraft(entry:)`: the entry's live food and amount, else no food and an `IngredientSnapshot` built from the entry's logged label (name, brand, basis, serving sizes, label nutrients, incomplete nutrients).
- A helper that returns drafts for given entries in `createdAt` order, one per entry, never merged.
- Tested against an in-memory store: a normal food, a deleted food (values match the logged label), a logged recipe portion (nested), gram and serving amounts, and a subset of a meal's entries.

### Editor Starting Content (App)

**Objective**: open the editor pre-filled without the import review (Plan Clarifications, "What does it open?").

A small value (name, servings, ingredient drafts) passed to `RecipeEditor` as a new optional parameter next to `imported:`. It fills `name`, `servings` (1) and `ingredients` directly, leaves the import review empty, and selects the name field's text. Photo, rating, method, source and cooked weight stay empty.

When opened from a meal and the on-device model is available, the editor starts a task that asks the suggester (with HealthCore's input and timeout) and applies the cleaned answer through HealthCore's replacement rule. It is cancelled when the editor closes. It never blocks typing or Save, and unavailability, failure or timeout leave the default name silently.

### Menus (App)

**Objective**: the entry points (Plan Clarifications, "Where does the action appear?").

- `MealSection.header`'s three-dot menu: Save as Recipe… after Copy Meal (and plan 44's Paste), for the whole meal; absent on empty meals.
- `LogView.menu(_:)`: Save as Recipe… when the chosen items are one meal header or entries all in one meal (using the selected entries only); disabled when they span meals.
- Mac: Food > Save Meal as Recipe… (⌥⇧⌘R) in `QuickLogCommands.swift`'s Food menu, driven by a new closure on `LogSelectionActions`, built in `LogView` from `selectedEntries` and `selectedMeal`; disabled otherwise.
- Not added to the single-row `.contextMenu` in `MealSection.entryRow` (iPhone, iPad compact width).

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Nutrition differs from the meal**: labels may have changed since logging.
    - **Mitigation**: documented behaviour; the editor's summary shows it before saving, and "Check amount" flags amounts that no longer convert.
- **The suggestion overwrites the user's typing**: it can arrive after the user starts editing.
    - **Mitigation**: HealthCore's replacement rule applies it only while the name equals the default; a unit test and a UI test with a delayed stub cover it.
- **Poor or odd model names**: the on-device model may return a sentence, quotes or nothing useful.
    - **Mitigation**: HealthCore's clean-up and length limit; the user reviews the name before Save, and nothing is saved automatically.
- **Import review blocks Save**: routing drafts through `RecipeImportReview` would mark them unmatched.
    - **Mitigation**: the separate starting-content value bypasses the review; a UI test saves a pre-filled recipe with a deleted-food ingredient.
</details>

<details>
<summary>Implementation Risks</summary>

- **Can't verify the real model in CI**: Vision and Apple Intelligence don't run on CI or the Mac VMs.
    - **Mitigation**: CI and the VMs verify the stubbed path; the real suggestion is checked on an Apple Intelligence device, and the PR says it is otherwise unverified.
- **Shortcut clash**: ⌥⇧⌘R could be taken by the time this lands.
    - **Mitigation**: check every `keyboardShortcut` in `HealthTracker/` at implementation; the existing Mac menu UI test asserts it.
- **Conflicts with plan 44**: both edit the three-dot menu, `menu(_:)` and the Log's selection helpers.
    - **Mitigation**: whichever lands second rebases; keep Save as Recipe… after the clipboard items.
</details>

## Success Criteria

### Primary Success Criteria

1. Save as Recipe… in a saved meal's three-dot menu opens the recipe editor with the meal's foods and amounts as ingredients in logged order (repeats kept separate), 1 serving, and the default name selected.
2. With foods of one meal selected (iPad regular width, Mac), Save as Recipe… uses only those foods; with a selection spanning meals it is disabled.
3. Saving creates a recipe whose per-serving nutrition uses the foods' current labels; Undo removes it; Cancel saves nothing. The meal and its Health data are unchanged.
4. With the stubbed suggester, the suggested name replaces the default when the name is untouched and not when the user has typed; with the model unavailable or failing, the default name stays and no error is shown. No network request is made.
5. An entry whose food was deleted appears as "Name (deleted)" with its logged values and doesn't block Save; a logged recipe portion becomes a nested recipe.
6. On the Mac, Food > Save Meal as Recipe… (⌥⇧⌘R) works for a selected meal or foods in one meal and is disabled otherwise.
7. `swift test` passes in `Packages/HealthCore`; HealthStore, LabelScanning and UI tests pass in CI.
8. Screenshots of the meal menu with Save as Recipe…, the selection menu (iPad, Mac), the pre-filled editor (iPhone, iPad, macOS; light and dark), and the Mac Food menu are in the PR and meet Demo Readiness, with a numbered-screenshot recording of meal → editor → Save → recipe in Foods → logged.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the default-name tests (note, blank note, locales, other year) and the suggestion rules (input dedupe and cap, clean-up, length limit, replacement only while untouched).
2. Run the HealthStore and LabelScanning tests (CI or `scripts/mac-vm/run.sh packages`): the stubbed name suggester, and drafts from a seeded meal with a normal food, a deleted food, a recipe portion, gram amounts, a repeated food, and a subset of entries.
3. Run `scripts/mac-vm/run.sh build`, then the new UI test with `-only-testing:` on iOS and macOS, seeded with `-seed-quick-logging YES` and `-stub-label-scanner YES`: open a lunch's three-dot menu, Save as Recipe…, check the ingredient rows, servings, and that the stub's suggested name replaces the default (and that typing first keeps the typed name); Save, find the recipe in Foods, Undo. On macOS, select two foods of one meal and use ⌥⇧⌘R (only those two become ingredients), and check the item is disabled with foods from two meals selected.
4. Capture the screenshots and recording in Success Criteria 8 as XCUITest attachments (evidence tests named `testEvidence…`, colour scheme switched with `setAppearance(_:in:)`). If the PR changes the Log or recipe editor screens without changing their test classes, add the `ui-evidence` label.
5. On a real Apple Intelligence iPhone or Mac (not CI or the VMs), save a seeded lunch as a recipe and confirm a sensible suggested name arrives; with Apple Intelligence off, the default name stays. Record the result in the PR, or mark it unverified.
6. Check against Demo Readiness: long food names in ingredient rows, a deleted-food row, the locale's date in the default name, VoiceOver labels on the new menu items.

## Documentation

- README.md, "Recipes": a **From a meal** bullet (Save as Recipe… in a meal's menu or for selected foods of one meal, Food > Save Meal as Recipe… ⌥⇧⌘R on the Mac, what's pre-filled, the on-device name suggestion and its fallback, deleted foods kept as "(deleted)", and that the meal is unchanged). README "Label scanning": note the on-device model also suggests recipe names, with no network.
- CLAUDE.md and AGENTS.md: no change (recipe writes already go only through `RecipeStore`; model tiers already go through `ScanModel`).

## Resource Requirements

### Development Skills

SwiftUI menus and `Commands`, the project's recipe editor and `RecipeStore`, SwiftData, Foundation Models, XCUITest.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or a Mac VM), Swift on Linux for HealthCore, and an Apple Intelligence device to check the real suggestion. No new dependencies (Foundation Models is already used).

## Integration Strategy

- Saving goes through `RecipeStore.save` inside the editor's existing `ModelContext.edit(undoManager:_:)`, so recalculation, undo, sync and backup work as for any recipe. No schema, backup or Health change.
- The Mac command reuses the Log's focused `LogSelectionActions` and its `selectedEntries` and `selectedMeal`, so the Food menu, the context menu and multiple windows agree on what is selected.
- The editor's import path is untouched; the new starting content is a second, independent entry.
- The name suggester rides on `ScanModel` and `LabelScanService`'s model list and stub mode, so availability and UI-test stubbing work as for label scanning and recipe import.

## Notes

### Ordering With Other Plans

- Plans 44 (copy, cut and paste) and 45 (drag between meals) touch the same Log menus and rows; whichever lands second rebases.

### Out of Scope

Turning several meals or a whole day into one recipe, model suggestions beyond the name (servings, method), a Private Cloud Compute tier for naming, merging repeated foods, replacing the meal's entries with the recipe, and favouriting or logging the new recipe.

## Change Log

- 2026-12-06: Created in autonomous mode from #116. One Open row (whether the meal changes).
- 2026-12-06: Refined (autonomous baseline review). Added deleted-food and nested-recipe handling from existing recipe rules, the changed-label note, and a check for the Mac shortcut.
- 2026-12-06: Refined with the user's answers (interactive). The meal stays as logged; a selection of foods in one meal makes a recipe from only those; name from the note, else type and date, selected; 1 serving; deleted foods kept as "(deleted)" with their logged values; repeats kept separate. Fixed the type name (`RecipeIngredientDraft`), added `RecipeIngredientDraft(entry:)` from an entry's logged label, replaced the `imported:` reuse with a separate editor starting-content value, reused the Log's `selectedEntries`/`selectedMeal` and `LogSelectionActions` for the Food menu in `QuickLogCommands.swift`, limited iPhone (and iPad compact) to the meal's three-dot menu, aligned with refined plan 44's menus, and added Integration Strategy.
- 2026-12-06: Added the user's decision to suggest the recipe name with the on-device Foundation Models model: default name shown at once, replaced by the suggestion only while untouched, fallback on unavailability, failure or timeout. Rules in HealthCore; a `RecipeNameSuggester` protocol and Foundation Models implementation in LabelScanning on `ScanModel` (on-device tier only), stubbed for tests; real-model check on an Apple Intelligence device.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: HealthCore naming rules] --> 002[Task 002: LabelScanning name suggester]
    001 --> 004[Task 004: App Save as Recipe]
    002 --> 004
    003[Task 003: HealthStore drafts from entries] --> 004
    004 --> 005[Task 005: UI tests, evidence and docs]
```

### ✅ Phase 1: Rules and Drafts
**Parallel Tasks:**
- ✔️ Task 001: HealthCore default name and name-suggestion rules
- ✔️ Task 003: HealthStore recipe ingredient drafts from logged entries

### ✅ Phase 2: Name Suggester
**Parallel Tasks:**
- ✔️ Task 002: LabelScanning on-device recipe name suggester (depends on: 001)

### ✅ Phase 3: App
**Parallel Tasks:**
- ✔️ Task 004: App Save as Recipe… with the pre-filled editor and name suggestion (depends on: 001, 002, 003)

### ✅ Phase 4: Tests and Docs
**Parallel Tasks:**
- ✔️ Task 005: UI tests, evidence screenshots and README (depends on: 004)

### Post-phase Actions

### Execution Summary
- Total Phases: 4
- Total Tasks: 5

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-06

### Results

Save as Recipe… is in a logged meal's ••• menu, in the Log's selection context menu (whole meal from its header, or the selected foods of one meal; disabled across meals), and in the Mac's Food menu as Save Meal as Recipe… (⌥⇧⌘R). It opens `RecipeEditor` through a new `start: RecipeStart?` value, with no import review: the foods and logged amounts as ingredients, 1 serving, and the default name from HealthCore's `MealRecipeName`, selected. LabelScanning's `RecipeNameSuggester` (on `ScanModel`, on-device tier only) and `RecipeNamer` suggest a dish name under HealthCore's `RecipeNameSuggestion` rules, replacing the default only while it is untouched. HealthStore's `RecipeIngredientDraft(entry:)` keeps a deleted food's logged label. New `MealRecipeTests` (gate and evidence), selection map and iPad list entries, and README sections. No schema, backup or Health change.

Verification: HealthCore `swift test` (325 passed); on the Mac VM, packages (HealthStore 136, LabelScanning with `RecipeNamerTests`), the warnings build (macOS and iPhone, no warnings), and `MealRecipeTests` on iOS (3/3) and macOS (4/4) with `--evidence`.

### Noteworthy Events

- The session was stopped mid-phase 1, which ended the task agents for tasks 1 and 3. Their code was already written; it was checked (HealthCore tests, then the Mac VM's package run) and kept. Tasks 2, 4 and 5 were then done directly by the plan agent rather than re-dispatched, since it already held the context.
- iOS dropped a text selection set before the name field took focus, so typing appended to the default name. Fixed by selecting again once focus arrives (`onChange(of: nameFocused)`).
- One macOS VM run had two "Not hittable" failures at the start of tests (the sidebar, a header menu) that passed on the same VM minutes earlier: a guest display problem, as the brief describes.
- CI run 47709658315 failed only on the iPad job: on the slow runner the stub's 4-second suggestion arrived before the delayed test read the default name. The test was split: the default name is checked with Apple Intelligence reported off (deterministic, and covers the unavailable fallback), and the typed-name test asserts only what holds in either order. The meal-menu evidence screenshot now waits for the menu to settle. iPad, iPhone and macOS then passed on the Mac VMs.
- Review gate result (verbatim):

{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code needs your approval before a shell command can write files in this workspace, and that approval wasn't given.\n\nThis is the command I tried to run:\n\n```\nprintf 'strikethroo-readiness:60343096-22b8-44e1-bc2d-69e0f89848ad\\n' > strikethroo-readiness.txt\n```\n\nIt writes that exact text with one trailing newline. If you approve the write, I'll run it again and check the file's bytes. You can also run it yourself. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code needs your approval before a shell command can write files in this workspace, and that approval wasn't given. This is the command I tried to run: ``` printf 'strikethroo-readiness:60343096-22b8-44e1-bc2d-69e0f89848ad\\n' > strikethroo-readiness.txt ``` It writes that exact text with one trailing newline. If you approve the write, I'll run it again and check the file's bytes. You can also run it yourself. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}

- The gate skipped, so an independent general-purpose review of `git diff origin/main...HEAD` was run instead. Acted on: (1) the suggestion re-focused the name field when it arrived, so it now selects only if the name is still focused; (2) the iOS typing test could race the stub and type without focus, so it now waits for the keyboard and uses a 4-second delay under the 5-second timeout; (3) the suggestion could be asked twice when the view reappears, so a run-once flag was added; (4) the timeout waited for a model that ignored cancellation, so it now resumes on whichever finishes first; (5) headers of several meals showed no item, so it now shows disabled; (7) a doc comment was reworded. Ignored: (6) an empty meal's header selected with another meal's foods isn't treated as spanning meals, because an empty meal has no foods and the selected foods are still all in one meal.

### Necessary follow-ups

- Check the real on-device suggestion on an Apple Intelligence iPhone or Mac (Self Validation 5).
