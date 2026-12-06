---
id: 31
summary: "Show the selected food's details in the Foods inspector, and show and edit the selected weight in the Weight inspector, on Mac and iPad"
created: 2026-12-04
---

# Plan: Foods and Weight Inspectors

## Original Work Order

This plan has no issue of its own. It came from the user's answers (2026-12-04) on the scope of #85 and #92 while refining plan 21:

> Foods and Weight: Add inspectors too

> Log inspector edits: Entry and meal

As recorded in plan 21: Foods and Weight get inspectors too, consistent with the Log design, kept minimal, and respecting read-only Health-origin weights.

Batch instruction: one consistent inspector design across Log, Today and Trends.

This plan was split out of plan 21 (inspector-pane) on 2026-12-04 at the user's request. Plan 21 keeps the shared inspector and the Log (entry and meal editing); this plan takes Foods and Weight.

## Plan Clarifications

These rows moved from plan 21 when it was split. Each keeps its original source. The shared decisions (platforms, shown by default, the save rule, the layout, ⌥⌘I, one item at a time, no data change) stay in plan 21 and apply here.

| Question | Answer |
| --- | --- |
| Is plan 21 split, and what does this plan cover? (split) | User (2026-12-04): plan 21 was split into four plans so that each lands as one PR. This plan (31) covers the Foods and Weight inspectors. It depends on plan 21. |
| Which platforms, and is the inspector shown by default? | User, recorded in plan 21: Mac and iPad in regular width; iPhone and compact iPad keep today's behaviour, so Weight's Edit… opens its sheet there. The inspector is shown by default; selection doesn't open a hidden one, but Weight's Edit… does. See plan 21. |
| What do Foods and Weight show? | User: both get inspectors, consistent with the Log design and kept minimal. Foods shows the selected food's details; Weight shows the selected weight's details and edits it, respecting read-only Health-origin weights. Every section has the Show/Hide Inspector button (added by plan 21). |
| Does Foods edit in the inspector? (new) | Assumption: no. It shows details and an **Edit…** button that opens today's `FoodForm` or `RecipeEditor` sheet. Editing a food doesn't match the Log's per-field pattern: `FoodForm` edits a whole `FoodDraft` with label validation and scan photos, saving it recalculates every recipe that uses the food (`RecipeStore.foodDidChange`) in one undo step, and `RecipeEditor` validates the ingredient list as a whole and blocks Save while an amount can't convert. Per-field saves would recalculate recipes on every commit and split one edit into many undo steps, and plans 17, 18 and 19 also change the recipe editor. So double-click and Edit… in Foods keep opening the sheet. |
| What does the Foods inspector show? (new) | Assumption, kept minimal: for one of the user's foods, its photo (`thumbnailData`), name, brand, favourite state, label basis and serving sizes, nutrients per label basis (the same rows and formatting as `ReferenceFoodDetail`), how often it was logged (`Food.loggedDescription`), and for a recipe its servings and ingredient list. Then the Edit… button. For a reference food (shown while searching), the content of `ReferenceFoodDetail` with its Add to My Foods button, so Show Details… no longer needs a sheet in regular width. Several selected: "N Foods Selected" (Merge Foods… stays in the menu and toolbar). |
| What does the Weight inspector show and edit? (new) | Assumption, matching the Log: for an app-origin weight, the value (in the display unit), time and note, edited in place with the Log's commit rule (plan 21). Each commit is one undo step named "Change Weight" through `WeightEntry.update`, which bumps its Health sync version. For a Health-origin weight (`origin == .health`), the same fields read-only, plus "From <source>" and a sentence that it can be changed or deleted in the Health app. Double-click and Edit… show the inspector and focus the value field instead of opening `WeightForm`, which stays for New Weight Entry everywhere and for Edit… in compact width. Several selected: "N Weights Selected". |
| How is a Health-origin weight described on the Mac? (refinement) | Auto-resolved from README and `project.yml` (the Active Energy row, now in plan 29): the Mac build has no HealthKit and gets Health data from the iPhone through iCloud sync, so the inspector names the source without claiming the Mac read Health itself. |
| Does this overlap other plans? | Auto-resolved, see Notes: plans 17 and 18 change `FoodRow` and the recipe editor, and the Foods inspector should show what they add if they land first; plan 19 may change the recipe editor; plan 23 changes how foods are added. |

## Executive Summary

Foods and Weight hide their details behind sheets. This plan uses plan 21's shared inspector on Mac and on iPad in regular width:

- **Foods**: the selected food's or recipe's details, with an Edit… button for the existing editor.
- **Weight**: the selected weight's details, edited in place, or read-only with its source for a weight from Apple Health.

Both use plan 21's layout, empty and multiple-selection states, Show/Hide control and save rule. It is all SwiftUI, verified only in CI and on a Mac. iPhone and compact iPad keep their current sheets.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| A food's details are only in its editor sheet; a reference food's are in a Show Details… sheet. | The inspector shows the selected food's or reference food's details; Edit… opens the editor sheet. | User's answer. |
| Weight's Edit… and double-click open `WeightForm` as a sheet. | The inspector shows and edits an app-origin weight in place; a Health weight is shown read-only with its source. | User's answer. |
| After plan 21, the Foods and Weight inspectors show only the shared empty state. | They show the selection. | User's answer. |

### Background

- `FoodsView` has a `List(selection:)` of `FoodListItem` (`.food(PersistentIdentifier)` or `.reference(String)`) on both platforms (iOS only in edit mode). Double-click opens `FoodForm` / `RecipeEditor` or the `ReferenceFoodDetail` sheet.
- `WeightView` has a `List(selection:)` of weights. Double-click and Edit… open `WeightForm` for app-origin weights only; Health-origin weights (`origin == .health`) are read-only and show "From <source>".
- Plan 21 provides the section-owned `.inspector`, the shared `InspectorPane` layout, the per-window `inspectorShown` (shown by default), the Show/Hide button, the "commit on submit or focus loss" save helper and the "open for editing" focus behaviour.

## Architectural Approach

```mermaid
flowchart LR
    Foods["FoodsView<br/>selected food"] --> I4["Food details<br/>Edit… opens existing sheet"]
    Weight["WeightView<br/>selected weight"] --> I5["Weight: value, time, note<br/>read-only if from Health"]
    I4 & I5 --> Shell["Shared InspectorPane layout and save rule (plan 21)"]
```

### Foods: The Selected Food's Details

**Objective**: Show what a food is without opening its editor (user's answer), kept minimal.

- On iPad in regular width, the Foods list gets single selection outside edit mode, as the Log does; edit mode keeps multiple selection for Merge.
- **One of the user's foods**: photo, name, brand, favourite state, label basis and serving sizes, nutrients per label basis, and `loggedDescription`. A recipe adds its servings and ingredient list (name and amount per row). An **Edit…** button presents the existing `FoodSheet.edit(food)` sheet; double-click does the same, as now.
- **A reference food**: `ReferenceFoodDetail`'s content (source, nutrition per 100 g) with Add to My Foods, extracted from its `NavigationStack` and toolbar so the sheet and the inspector share it. In regular width, double-click and Show Details… show the inspector instead of the sheet; compact width keeps the sheet.
- **Several selected**: "N Foods Selected". **None**: the empty state.
- If plan 17 or 18 lands first, the inspector also shows the stale-ingredient warning or the recipe's photo and rating, reusing their row code. Otherwise those plans add it (see Notes).

### Weight: The Selected Weight's Details

**Objective**: Show and edit a weight in place, respecting Health-origin weights (user's answer).

- On iPad in regular width, the Weight list's existing `List(selection:)` drives the inspector, as on the Mac.
- **An app-origin weight**: Weight (a `NumberField` in the display unit), Time and Note, saved with the shared save rule through `WeightEntry.update(kilograms:timestamp:note:)` with the undo name "Change Weight". A value ≤ 0 isn't saved, as in `WeightForm`. The weight list re-sorts after a time change, and the selection stays on the weight.
- **A Health-origin weight**: the same values as read-only text, "From <source>" (`healthSourceName`, or "Apple Health"), and "To change or delete this weight, use the Health app." No fields can be edited, and Edit… stays unavailable as now.
- Double-click and Edit… open the inspector and focus the value field in regular width; compact width keeps `WeightForm`. New Weight Entry keeps `WeightForm` everywhere.
- **Several selected**: "N Weights Selected". **None**: the empty state.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **List selection on iPad outside edit mode** (Foods, Weight): single selection must not break swipe actions, context menus or Foods' edit-mode multiple selection. (Moved from plan 21's shared risk.)
    - **Mitigation**: enable it only in regular width and outside edit mode, and keep the existing swipe and context-menu actions. iPad UI tests select, edit and delete.
- **Live edits, undo and Health sync**: a weight change bumps the weight's Health sync version, so saving while typing would make many undo steps and sync bumps.
    - **Mitigation**: plan 21's shared save rule: commit on submit, focus loss, or a picker or stepper change only, one `ModelContext.edit` per commit.
- **Selection lost by an edit**: a weight's time change re-sorts the list.
    - **Mitigation**: the edit keeps the selection on the weight, and UI tests check the inspector still shows it after the edit.
</details>

<details>
<summary>Implementation Risks</summary>

- **Overlapping edits**: plans 17 and 18 change `FoodsView.swift`'s `FoodRow` and the recipe editor; plan 19 may change the recipe editor; plan 23 changes how foods are added.
    - **Mitigation**: rebase on `main` before opening the PR. The Foods inspector doesn't change `FoodRow` or the recipe editor.
- **UI tests that double-click to edit on Mac**: tests that expect the Edit Weight sheet on Mac or iPad break.
    - **Mitigation**: move them to the inspector flow, and keep compact-width iPhone tests for the sheet.
</details>

## Success Criteria

### Primary Success Criteria

1. On Mac and regular-width iPad, selecting a food shows its details (a recipe also its ingredients), and Edit… opens the existing editor. Selecting a reference food shows its details with Add to My Foods.
2. On Mac and regular-width iPad, selecting an app-origin weight lets the inspector change its value, time and note, each one undo step. A Health-origin weight shows its values and source read-only, with no editable field.
3. iPhone and compact-width iPad behaviour is unchanged: Weight's Edit… opens its sheet, and Foods keeps its sheets.
4. The UI tests pass in CI.
5. Screenshots of every Foods and Weight inspector state below, on macOS and iPad, are in the PR description and meet the Demo Readiness checklist in `POST_EXECUTION.md`.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm it still passes.
2. Push and confirm CI's macOS, iPhone and iPad UI test jobs pass.
3. UI tests attach screenshots (XCUITest attachments, exported to CI's `ui-media` artifact), on macOS and on iPad, in light mode, using realistic sample data (`-seed-recipes YES` for Foods; `-seed-trends YES` for Weight):
   - Foods: a food with a photo; a recipe with ingredients; a reference food while searching; several selected; nothing selected.
   - Weight: an app-origin weight; a Health-origin weight (on iPad through the existing Health stub `HealthUITests` uses; on the Mac, one Health-origin weight added to the `-seed-trends` data); several selected.
4. Numbered screenshots record the multi-step flow (XCTest can't screen-record under `xcodebuild test`, as earlier plans found): select a weight → change it → undo. Make a video from them for the PR.
5. UI tests check the edits: change a weight and confirm the row changes; confirm a Health-origin weight has no editable field.
6. Look at each downloaded screenshot and check it against Demo Readiness: no truncation with long food names, locale number and unit formatting, VoiceOver labels on every editable field.
7. Say in the PR which items only CI or a real Mac verified.

## Documentation

- README.md: the Foods and Weight sections get one sentence each: on Mac and iPad the inspector shows a selected food, and edits a selected weight. No AGENTS.md exists. CLAUDE.md needs no change.

## Resource Requirements

### Development Skills

SwiftUI `inspector`, `List` selection and focus on macOS and iPadOS; SwiftData undo through the existing `ModelContext.edit`; XCUITest on macOS and iPad.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or the `utm-mac-1` VM), `xcodegen`. No new dependencies.

## Integration Strategy

The change is confined to the app target. No schema, backup, Health sync or Siri change: weight edits use the existing `WeightEntry.update`, which already bumps the Health sync version. The UI test seed gains one Health-origin weight in `-seed-trends`.

## Notes

### Ordering With Other Plans

Suggested overall order: plan 28 first; then plans 15, 16, 17, 18, 20, 21, 22, 23, 26 and 27 in any order; then plan 19 (after 20), 25 (after 26), 29 (after 21 and 22), 30 and 31 (after 21); plan 24 last. Separately, plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

- **Lands after:**
  - plan 21 (inspector pane: shared inspector and Log), required. It builds on plan 21's shared inspector and save rule.
  - plan 28 (build warnings CI gate), recommended. Once plan 28's CI gate is in, every later PR must build without warnings.
- **Lands before:**
  - plan 24 (UI text review), user decision. Plan 24 reviews the text on the screens this plan adds or changes.
- **No required order (whichever lands second rebases):**
  - plan 17 (stale recipe ingredients) and plan 18 (recipe photo and rating) and plan 19 (recipe import): The recipe editor and the Foods list; if plan 17 or 18 lands before plan 31, the Foods inspector shows what it adds, otherwise plan 31 adds it.
  - plan 23 (Add Food dialog): How foods are added and listed.

- **Depends on plan 21** (shared inspector shell, save rule and Log). Land it first.
- **Plans 17 (stale recipe ingredients, #74) and 18 (recipe photo and rating, #90)** change `FoodRow` and the recipe editor. This plan doesn't change either. Plan 17's Notes leave "the inspector for a flagged recipe should show the same warning" to plan 21 (now this plan), and plan 18's leave the photo and rating in the inspector: whichever of them has landed, the Foods inspector shows its addition; whichever lands later adds it to the inspector itself.
- **Plan 19 (recipe extraction, #89)** may change the recipe editor; the Foods inspector only opens it.
- **Plan 23 (add-food-dialog, #86)** changes how foods are added and listed in Add Food. Rebase whichever lands second.
- **Plan 24 (ui-text-review, #82)** may reword the inspector's strings. Write them plainly and in the existing style.
- Not in scope: editing a food or recipe in the inspector, bulk edits, and any iPhone or compact-width change.

## Change Log

- 2026-12-04: Split out of plan 21 at the user's request so the Foods and Weight inspectors land as their own PR. Their clarifications, design, risks, criteria, screenshots and the overlaps with plans 17, 18, 19 and 23 moved here unchanged; nothing was re-decided.
- 2026-12-04: Added an "Ordering With Other Plans" section listing which plans this one lands before and after, from one dependency graph shared by plans 15 to 31.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: Weight inspector] --> 003[Task 003: UI tests and README]
    002[Task 002: Foods inspector] --> 003
```

### ✅ Phase 1: Inspectors
**Parallel Tasks:**
- ✔️ Task 001: Weight inspector
- ✔️ Task 002: Foods inspector

### ✅ Phase 2: Verification
**Parallel Tasks:**
- ✔️ Task 003: Foods and Weight inspector UI tests and README (depends on: 001, 002)

### Post-phase Actions

### Execution Summary
- Total Phases: 2
- Total Tasks: 3

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-06

### Results
- Foods inspector (`FoodInspector.swift`): a food's or recipe's photo, favourite, label basis and serving sizes or servings, cooked weight and rating, logged count, stale-ingredient warning, ingredients and nutrients, with Edit… (at the top) opening the existing editor sheet. A reference food shows `ReferenceFoodDetail`'s shared sections (`ReferenceFoodSections`) with Add to My Foods; Show Details… and double-click show it in the inspector where available. `FoodsView` now owns its `.sectionInspector`.
- Weight inspector (`WeightInspector.swift`): an app weight's value, time and note save in place through `WeightEntry.update`, one undo step each ("Change Weight"); a Health weight is read-only with its source. Edit… and double-click open the inspector and focus the value; compact width keeps `WeightForm`.
- iPad: Foods and Weight lists select on tap outside edit mode where the inspector is available; a tapped scan still opens its review.
- `-seed-health-weight` UI test seed; `FoodsWeightInspectorTests` (macOS and iPad list); `ReferenceFoodsTests` follows reference details into the inspector on Mac and iPad. README notes both inspectors.

### Noteworthy Events
- The first iPhone build failed on a ternary returning `nil` or a method reference for an optional closure (a compiler crash, "failed to produce diagnostic"); rewritten with `if`/`return`.
- iPad's inspector form loads rows lazily, so Edit… and Add to My Foods moved to the top of their inspectors.
- An identifier on the ingredients `Section` overrode the rows' identifiers; removed.
- Code review gate: `{"kind":"skipped","reason":"no-reviewer-candidate","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ... codex/cursor/gemini/copilot/opencode: Harness executable not found on PATH."}` (detail abridged: the Claude harness was refused the readiness-file write, as expected here).
- Independent review (fresh subagent) findings, all fixed: (1) a time or note change rewrote the weight from its rounded display value, drifting kilograms and syncing to Health — now only a changed value is passed; (2) `ReferenceFoodsTests.waitForDetail` read `label` (macOS puts text in `value`) — now `[showing:]`; (3) `FoodsContextMenu`'s `if/else` rebuilt the iPad list on entering edit mode — replaced by one `contextMenu` with an optional primary action; (4) two test assertions could pass vacuously — the Mac test now waits for the value field's keyboard focus, and the iPad value is cleared with deletes instead of a double tap that could select part of "84.3"; (5) the multiple-selection count included hidden rows — it now counts shown items. None ignored.

### Necessary follow-ups
- None required. Plan 24 (UI text review) may reword the inspector strings.
