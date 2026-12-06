---
id: 49
summary: "Add Save as Recipe… to a logged meal's menu, opening the recipe editor pre-filled with the meal's foods and amounts as ingredients"
created: 2026-12-06
---

# Plan: Turn a Meal Into a Recipe

## Original Work Order

> **#116: Take a meal and turn it into a recipe**
>
> (No body and no comments.)

## Plan Clarifications

The plan was written and refined in autonomous mode while the user was away. Rows marked **Open — needs user** wait on the user; every other row says where its answer came from.

| Question | Answer |
| --- | --- |
| Does the meal itself change? | **Open — needs user.** Recommended (A): no. The meal keeps its entries; the recipe is a new food the user can log next time. (B) After saving, the meal's entries are replaced by one serving of the new recipe, in the same undoable change (deleting the entries' Health samples through `HealthRecords.delete` and logging the recipe portion). (A) keeps the day's record as logged and touches no Health data. Until answered, the plan assumes (A). |
| Where does the action appear? | Assumption, following the Log's menus: "Save as Recipe…" in a saved meal's three-dot menu (iPhone, iPad, Mac) and in the Log's selection context menu when one meal (its header, or entries in one meal) is selected. On the Mac also Food > Save Meal as Recipe… (⌥⇧⌘R, unused today; confirm at implementation), per the Mac-assed rule. Not on empty meals (no foods). |
| What does it open? | Auto-resolved from the recipe editor (`RecipeEditor`), which already takes pre-filled content for imports (`imported:`): the same editor, pre-filled, with nothing saved until the user presses Save, through `RecipeStore.save`. Cancel saves nothing. |
| How is it pre-filled? | Assumption: name from the meal's note if it has one, else the meal type and date ("Lunch, 6 Dec"), selected so it's easy to replace; 1 serving (the meal was one portion); no cooked weight; each entry becomes an ingredient with its food and amount, in the meal's order. Method, source, photo and rating empty. |
| What about an entry whose food was deleted? | Auto-resolved from README "Recipes" ("Deleting a food keeps it in the recipes that used it as 'Name (deleted)'"): the ingredient is kept with the entry's label snapshot and no food, shown as "Name (deleted)", as recipes already do. |
| What if a food's label changed since it was logged? | Auto-resolved from CLAUDE.md's recipe rules: the recipe uses the food's current label (recipes are recalculated from foods), so its nutrition can differ from the meal's logged snapshot. An amount that no longer converts shows the editor's existing "Check amount". The editor's live summary shows the result before saving. |
| Are repeated foods merged? | Assumption: no; each entry is its own ingredient, as logged. The user can edit them. |
| Can a logged recipe portion be an ingredient? | Auto-resolved from `RecipeGraph`: yes, as a nested recipe; it can't loop because the new recipe doesn't exist yet. |
| Where does the code live? | Auto-resolved from CLAUDE.md: the default name and the ingredient order in HealthCore (a small rule tested on Linux); building the editor's drafts from a `Meal` in HealthStore next to `IngredientDraft`; menus and the editor entry point in the app. |
| Is backwards compatibility needed? | Auto-resolved: no stored data or format change. |
| Is the new recipe also a favourite or logged? (refinement) | Assumption: no, it's saved like any new recipe (not asked for). |

## Executive Summary

A meal the user eats again, built from several foods, has to be rebuilt by hand as a recipe today. This plan adds Save as Recipe… to a logged meal's menu. It opens the recipe editor pre-filled with the meal's foods and amounts as ingredients, one serving, and a name from the meal's note or type and date. The user adjusts it and saves; the recipe is then an ordinary food, logged in servings, and recalculated when its foods change.

Nothing changes in the meal (pending the open question), and nothing is saved until the user presses Save, through the existing `RecipeStore.save` path, so it's one undoable change. The rule is small HealthCore code; the drafts are built in HealthStore; the UI reuses the recipe editor's existing pre-fill entry point.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| A recipe is built ingredient by ingredient in the editor. | A logged meal's menu has Save as Recipe…, opening the editor with its foods as ingredients. | #116. |
| The recipe editor pre-fills only from an import (`imported:`). | It also pre-fills from a meal. | Reuses the editor instead of a new form. |

### Background

- `RecipeEditor(recipe:imported:undoManager:)` (`HealthTracker/Foods/RecipeEditor.swift`) takes an import to pre-fill; `IngredientDraft(food:amount:)` and `IngredientSnapshot` are in HealthStore's `RecipeStore.swift`.
- The meal's three-dot menu is in `LogView.swift`'s `MealSection.header`; the selection context menu is `LogView.menu(_:)`.
- Plan 44 adds Paste to the same menu; plan 45 adds drag to the same rows. No required order.

## Architectural Approach

```mermaid
flowchart LR
    M[Meal menu / selection menu / Food menu] -->|Save as Recipe…| B[HealthStore: drafts from Meal]
    B --> E[RecipeEditor pre-filled]
    E -->|Save| S[RecipeStore.save: one undoable change]
    E -->|Cancel| X[nothing saved]
```

### Pre-fill Rule (HealthCore)

**Objective**: the default name and order, tested on Linux.

A function that gives the default recipe name from a meal's note, type and day (locale-formatted date), and keeps the entries' order.

### Drafts From a Meal (HealthStore)

**Objective**: one place that maps entries to ingredients.

A function that returns the editor's ingredient drafts from a `Meal`'s `sortedEntries`: `IngredientDraft(food:amount:)` when the entry's food exists, else a draft with the entry's snapshot and no food. Tested against an in-memory store (deleted food, nested recipe, gram and serving amounts).

### Menus and Editor (App)

**Objective**: the entry points.

- Save as Recipe… in the saved meal's three-dot menu and the selection context menu, presenting the recipe editor sheet with a meal pre-fill (the editor's `imported:` path generalised to a pre-fill value).
- Food > Save Meal as Recipe… with its shortcut, enabled for one selected meal through the Log's focused selection actions.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Nutrition differs from the meal**: labels may have changed since logging.
    - **Mitigation**: documented behaviour; the editor's summary shows it before saving, and "Check amount" flags amounts that no longer convert.
</details>

<details>
<summary>Implementation Risks</summary>

- **The Open row changes the scope**: (B) adds a Health-affecting replace step.
    - **Mitigation**: don't execute until answered.
- **Shortcut clash**: ⌥⇧⌘R could be taken by the time this lands.
    - **Mitigation**: check every `keyboardShortcut` in `HealthTracker/` at implementation; the existing Mac menu UI test asserts it.
</details>

## Success Criteria

### Primary Success Criteria

1. Save as Recipe… in a saved meal's menu opens the recipe editor with the meal's foods and amounts as ingredients in order, 1 serving, and the default name.
2. Saving creates a recipe whose per-serving nutrition is computed from the foods' current labels; Undo removes it; Cancel saves nothing. The meal is unchanged (per the Open row's default).
3. An entry whose food was deleted appears as "Name (deleted)" with its snapshot; a logged recipe portion becomes a nested recipe.
4. On the Mac, Food > Save Meal as Recipe… (with its shortcut) works for one selected meal and is disabled otherwise.
5. `swift test` passes in `Packages/HealthCore`; HealthStore and UI tests pass in CI.
6. Screenshots of the meal menu with Save as Recipe…, the pre-filled editor (iPhone, iPad, macOS; light and dark), and the Mac Food menu are in the PR and meet Demo Readiness, with a numbered-screenshot recording of meal → editor → Save → recipe in Foods → logged.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the default-name tests (note, no note, locales).
2. Run the HealthStore tests (CI or `scripts/mac-vm/run.sh packages`): drafts from a seeded meal with a normal food, a deleted food, a recipe portion and gram amounts.
3. Run `scripts/mac-vm/run.sh build`, then the new UI test with `-only-testing:` on iOS and macOS, seeded with `-seed-quick-logging YES`: open a lunch's menu, Save as Recipe…, check the ingredient rows, Save, find the recipe in Foods, Undo, and check the Mac menu item and shortcut.
4. Capture the screenshots and recording in Success Criteria 6 as XCUITest attachments (evidence tests named `testEvidence…`, colour scheme switched with `setAppearance(_:in:)`).
5. Check against Demo Readiness: long food names in ingredient rows, the date in the default name uses the locale.

## Documentation

- README.md, "Recipes": a **From a meal** bullet (Save as Recipe… on a logged meal, the Mac command and shortcut, what's pre-filled, and that the meal is unchanged).
- CLAUDE.md: no change (recipe writes already go only through `RecipeStore`).

## Resource Requirements

### Development Skills

SwiftUI menus and `Commands`, the project's recipe editor and `RecipeStore`, SwiftData, XCUITest.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or a Mac VM), Swift on Linux for HealthCore. No new dependencies.

## Notes

### Ordering With Other Plans

- Plans 44 (copy, cut and paste) and 45 (drag between meals) touch the same Log menus and rows; whichever lands second rebases.

### Out of Scope

Turning several meals or a whole day into one recipe, merging repeated foods, and replacing the meal's entries (unless the Open row picks B).

## Change Log

- 2026-12-06: Created in autonomous mode from #116. One Open row (whether the meal changes).
- 2026-12-06: Refined (autonomous baseline review). Added deleted-food and nested-recipe handling from existing recipe rules, the changed-label note, and a check for the Mac shortcut.
