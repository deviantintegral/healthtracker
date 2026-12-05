---
id: 17
summary: "Flag recipes in the Foods list whose ingredient amounts no longer convert after the ingredient food's label changed, naming the ingredients, until the user fixes them"
created: 2026-12-04
---

# Plan: Flag Recipes with Stale Ingredients

## Original Work Order

> **#74: Recipes: flag ingredients whose amount no longer converts after a food's label changes**
>
> Follow-up from plan 10's independent review (PR #53), item 4, not fixed in that PR.
>
> When a food used as a recipe ingredient is edited and its new label can't convert the ingredient's stored amount (for example the serving unit changes from grams to a count with no weight), that ingredient row silently keeps its previous nutrition values. Only the recipe editor shows the problem.
>
> Suggested: mark the recipe in the Foods list as needing attention (and say which ingredient) until the user fixes the amount, so day totals aren't quietly based on stale values.
>
> 🤖 Generated with [Claude Code](https://claude.com/claude-code)

## Plan Clarifications

The user was not available; this plan was written in autonomous mode. Every row says where its answer came from. Nothing here is a user answer. **Update 2026-12-04:** the user has since answered every open question in conversation; those rows are now marked **User**.

| Question | Answer |
| --- | --- |
| What makes an ingredient "stale"? | Auto-resolved from `RecipeStore.recalculate(_:)` (`Packages/HealthStore/Sources/HealthStore/RecipeStore.swift`): a row whose `food` still exists and whose `amount` can't be scaled by that food's **current** label (`ServingScaler.canScale` is false). That is exactly the case where recalculation keeps the previous snapshot. Deleted foods (`food == nil`) are not stale: they keep their snapshot on purpose. |
| Store a "needs attention" flag, or derive it? | Assumption: derive it from the stored rows and the live food each time it is shown. A stored flag would need a SwiftData schema change, a backup-format change and sync handling, and could drift from the data. Deriving it also catches label changes that arrive by iCloud sync, a scan's Update Existing (`Food.replaceLabel`) or a merge (`Food.merge`), with no extra write paths. |
| Is backwards compatibility needed? | Auto-resolved: nothing to keep compatible. No schema, backup or sync change, because nothing new is stored. |
| Where is the recipe flagged? | Assumption, from the issue: on the recipe's row in the Foods list (all foods, Favourites and search results, which share `FoodRow`). The recipe editor already marks the row ("This amount can't be converted for this food. Choose another amount.") and blocks Save until it is fixed, so it is unchanged. |
| How does the flag say which ingredient? | Assumption: a line under the recipe's summary with a warning icon and text naming the ingredients, for example "Check amount: Rolled oats" or "Check amounts: Rolled oats, Milk". Text and icon together, so it doesn't rely on colour, and VoiceOver reads it as part of the row. |
| Should the Add Food picker (`EntryForm`), Siri or Log Again also warn before a stale recipe is logged? | **User** (2026-12-04): chose the recommended default: **no**. The issue asks for the Foods list only. Logging a flagged recipe still works and uses its last good values. |
| Is a recipe that contains a flagged recipe also flagged? | **User** (2026-12-04): chose the recommended default: **no**: only the recipe that directly holds the stale ingredient. The outer recipe's own ingredient amounts all convert, and fixing the inner recipe recalculates the outer one through `RecipeStore`. |
| How is a flag cleared? | Auto-resolved from `RecipeStore.save`: opening the recipe and choosing an amount the food's label can convert (or removing the ingredient), then saving. Save already refuses an unscalable amount, and refreshes the row's snapshot from the live food. Changing the food's label back also clears it, since the flag is derived. |
| Do past log entries change? | Auto-resolved: no. `FoodEntry` keeps its own snapshot (README, Recipes "Recalculate"). Fixing a recipe changes future portions only. |
| Which label edits can make an amount stale? (refinement) | Auto-resolved from `FoodDraft` (`servingGrams` is optional) and `ServingScaler`: removing a serving's gram or millilitre weight (grams or millilitres amounts stop converting), renaming or removing the serving an amount names (`EntryAmount.servings(_, servingName:)`), and switching the basis between per 100 g and per 100 ml with no serving that bridges them. A nested recipe used in grams whose cooked weight is cleared is the same case. The rule covers all of these; tests cover the weight and rename cases. |
| Which name does the warning show for an ingredient? (refinement) | Assumption: the live food's current name, since the food still exists and that is what the user will see in Foods and in the editor. The row's snapshot name may be older. |
| Does the warning appear without a restart after Edit Food, and go away on Undo? (refinement) | Assumption: yes. `FoodRow` reads the recipe's rows and their foods inside its body, and SwiftData models are observable, so the row redraws when those change. Undo restores the label, so the derived flag clears. The UI test checks the first case; on macOS it also checks ⌘Z (see Self Validation). |

## Executive Summary

When a food used in a recipe gets a new label that can't convert the ingredient's amount (100 g of oats, after the oats' serving loses its gram weight), `RecipeStore` keeps that ingredient's previous snapshot so the recipe doesn't silently lose it. The recipe's per-serving nutrition is then based on the old label, and only the recipe editor shows it. Someone logging the recipe has no reason to open the editor.

This plan flags such a recipe in the Foods list. Its row gets a warning line naming the ingredients whose amounts need checking. Tapping the row opens the recipe editor as today, where the ingredient is already marked and Save is blocked until the amount is fixed. Saving refreshes the snapshot from the food's new label and the flag goes away.

The flag is derived, not stored: a small HealthStore helper lists a recipe's ingredient rows whose live food can't scale their amount, using the same `ServingScaler.canScale` check `RecipeStore.recalculate` uses to decide to keep the old snapshot. No schema, backup or sync change is needed, and label changes from any path (Edit Food, a scan's Update Existing, a merge, or another device by iCloud) are caught.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| A recipe whose ingredient amount no longer converts looks normal in the Foods list. | Its row shows a warning line naming the ingredients to check. | The user sees that the recipe's nutrition is based on an old label before logging it. |
| `RecipeStore.recalculate` keeps the old snapshot silently, by design. | Unchanged. The same rule is exposed as a read-only helper that names the stale rows. | One definition of "stale", shared by recalculation and the flag. |
| The recipe editor marks the ingredient and blocks Save. | Unchanged. It is where the user fixes the amount. | The fix path already exists and is tested. |

### Background

- Recipes are `Food`s with `recipeServings` set and ordered `RecipeIngredient` rows (`food`, `amount`, `snapshot`), in `Packages/HealthStore/Sources/HealthStore/SchemaV6.swift` (`isRecipe`, `sortedIngredients`). The current schema is `SchemaV7`.
- `RecipeStore.recalculate(_:)` refreshes each row's snapshot from its food only when `ServingScaler.canScale(row.amount, basis:servings:)` (HealthCore, `Nutrition/Serving.swift`) holds for the food's current label. Otherwise the row keeps its snapshot, and the recipe's label is computed from it.
- `RecipeIngredientDraft.label` uses the live food's label, so the editor's `RecipeStore.calculate` reports `.unscalableIngredient(index:)` and `IngredientRow` in `HealthTracker/Foods/RecipeEditor.swift` shows the warning.
- The Foods list is `HealthTracker/Foods/FoodsView.swift`. `FoodRow` shows the name, a fork-and-knife marker for recipes and `Food.energySummary(in:)` ("Recipe · 4 servings · 350 kcal per serving"), with the accessibility identifier `food-row-<name>`.
- UI tests seed recipes with `-seed-recipes` (`HealthTracker/App/UITestSeed.swift`, `seedRecipes`) and drive them in `HealthTrackerUITests/RecipeTests.swift`.

## Architectural Approach

```mermaid
graph LR
    A[Food label edited<br/>Edit Food, scan, merge, sync] --> B[RecipeStore.recalculate<br/>keeps old snapshot when<br/>amount can't scale]
    B --> C[Stored recipe rows]
    C --> D[RecipeStore stale-ingredient helper<br/>live food + canScale]
    D --> E[FoodRow warning line<br/>names the ingredients]
    E --> F[Recipe editor<br/>existing warning, fix amount, Save]
    F --> C
```

### Stale-ingredient rule in HealthStore

**Objective**: one read-only definition of a stale ingredient, shared with recalculation.

Add a `RecipeStore` helper that returns a recipe's stale ingredient rows, in recipe order: rows whose `food` is live (not `nil`, not deleted) and whose `amount` the food's current label can't scale. `RecipeStore.recalculate` uses the same predicate to decide whether to keep a row's snapshot, so the two can't diverge. A non-recipe food has none. It lives in HealthStore because it reads SwiftData models; the scaling rule itself stays in HealthCore's `ServingScaler`, which is already Linux-tested. It is covered by `HealthStoreTests` (macOS CI), next to `RecipeStoreTests`.

### Foods list warning

**Objective**: make the problem visible where recipes are picked and reviewed.

`FoodRow` shows, for a recipe with stale ingredients, an extra line under the summary: a warning icon and "Check amount: <name>" (or "Check amounts: <name>, <name>"), using each row's live food name (see Plan Clarifications). It uses the same orange `exclamationmark.triangle.fill` the recipe editor uses, plus text, so it doesn't rely on colour. The row's combined accessibility label includes it, and the line gets an accessibility identifier (`food-attention-<recipe name>`) for UI tests. Long ingredient lists wrap rather than truncate. Nothing else in the row or the list changes; tapping still opens the recipe editor.

### Fixing the recipe

**Objective**: confirm the existing editor path clears the flag.

No editor change. Choosing a convertible amount (or removing the ingredient) and saving goes through `RecipeStore.save`, which writes the live label into the row's snapshot, so the helper no longer reports it and the Foods row loses its warning.

### Test data and UI tests

**Objective**: realistic evidence and a regression test on both platforms.

Extend `seedRecipes` with a recipe that has a stale ingredient, made the way a user would: save it through `RecipeStore`, then change an ingredient food's label so the stored amount no longer converts, and call `RecipeStore.foodDidChange` (for example "Overnight oats" with 80 g of "Rolled oats", whose label then becomes "1 packet" with no weight). Existing `RecipeTests` assertions on other recipes must still hold. A new UI test (iOS and macOS) opens Foods, asserts the flag names the ingredient, takes screenshots, opens the recipe, changes the amount to a serving, saves, and asserts the flag is gone. The dark-mode screenshot test adds the flagged row.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **List performance**: computing the flag faults each recipe's ingredient rows and their foods while the list draws.
    - **Mitigation**: only recipes are checked, recipe counts are small, and the check is a few arithmetic calls per row. If it shows up in profiling, cache per row identity; don't add it up front.
- **Row doesn't redraw** after an ingredient food's label changes, because observation doesn't reach through the relationship.
    - **Mitigation**: the UI test edits the food through Edit Food and asserts the warning appears without relaunching. If observation misses it, the row reads the stale list in a way that registers the dependency (for example from the list's own query of foods), not a timer or manual refresh.
- **Rule drift**: the flag and recalculation could disagree about what is stale.
    - **Mitigation**: both use one predicate in `RecipeStore`, with tests for a stale row, a convertible row and a deleted-food row.
</details>

<details>
<summary>Implementation Risks</summary>

- **Seed changes break existing UI tests**: a new seeded recipe changes the Foods list that `RecipeTests` and other seeded tests look at.
    - **Mitigation**: give it a distinct name, assert by identifier, and run the existing recipe tests unchanged.
- **Overlap with other open plans** that touch `FoodRow` or `RecipeEditor` (see Notes).
    - **Mitigation**: the change to `FoodRow` is one added line; whichever lands second rebases.
</details>

## Success Criteria

### Primary Success Criteria

1. After an ingredient food's label changes so a recipe's stored amount can't convert, the recipe's Foods row names that ingredient with a warning icon and text, on iOS and macOS, with no restart.
2. Fixing the amount in the recipe editor and saving removes the warning; changing the food's label back also removes it.
3. Recipes whose ingredients all convert, and recipes with deleted ingredients, show no warning.
4. No SwiftData schema, backup format or sync change.
5. `HealthStoreTests` cover the helper (stale, convertible, deleted food, non-recipe), and `swift test` passes in `Packages/HealthCore`.
6. Screenshots of the flagged Foods row (iOS and macOS, light and dark) and of the recipe editor showing the same ingredient, plus numbered screenshots of the fix flow, are in the PR description and meet the Demo Readiness checklist.

## Self Validation

1. Run `cd Packages/HealthCore && swift test` and confirm it passes (no HealthCore change is expected, so this is a regression check).
2. Search for every place that decides a recipe row keeps its snapshot, and confirm `RecipeStore.recalculate` and the new helper call the same predicate.
3. Add `HealthStoreTests` cases: a recipe with 80 g of a food whose label becomes a weightless serving reports that row; a gram-convertible row and a deleted-food row are not reported; saving the recipe with a serving amount clears it. Confirm they pass in CI's `Test HealthStore and HealthSync` step.
4. Add a `RecipeTests` UI test that launches with `-seed-recipes`, asserts `food-attention-Overnight oats` contains "Rolled oats", attaches screenshots ("Recipes 10 Foods with a stale ingredient", "Recipes 11 Stale ingredient in the editor"), changes the amount to 1 packet, saves, asserts the warning is gone, and attaches a screenshot after the fix. In the same test, edit a convertible recipe's ingredient through Edit Food (remove its serving's gram weight), assert the warning appears on that recipe without a relaunch, and on macOS press ⌘Z and assert it clears. Add the flagged row to the dark-mode screenshot test.
5. Push and let CI run on iOS Simulator and macOS. Download `ui-media` (`gh run download <run-id> -n ui-media`), look at each new screenshot, and confirm the warning names the ingredient and nothing truncates or overlaps.
6. Check the Foods row against Demo Readiness (VoiceOver reads the warning with the row, icon plus text, larger Dynamic Type on iOS). Record iPad, a real Mac and VoiceOver as unverified if CI can't show them.
7. Embed the screenshots in the PR description per `POST_EXECUTION.md` and verify each attachment URL returns HTTP 200.

## Documentation

- `README.md`, Recipes: add to "Recalculate" that if an ingredient's new label can't convert its amount, the ingredient keeps its previous values and the recipe is flagged in Foods with the ingredient's name until the amount is fixed in the recipe editor.
- `CLAUDE.md`: no change. The existing Recipes convention (write recipes only through `RecipeStore`) already covers this; the helper is read-only.
- `docs/backup-format.md`: no change, nothing new is stored.

## Resource Requirements

### Development Skills

- SwiftUI list rows and accessibility on iOS and macOS, SwiftData models and `RecipeStore`, Swift Testing in HealthStore, and XCUITest screenshots.

### Technical Infrastructure

- The existing CI macOS and iOS Simulator jobs. App and UI code can't be built in the Linux VM, so app changes are verified only by CI or on a Mac. No new dependencies.

## Integration Strategy

The helper is added beside `RecipeStore.recalculate` and used by it, so behaviour of recalculation doesn't change. `FoodRow` is the only UI change. The recipe editor, logging, Siri, backup and sync are untouched.

## Notes

### Ordering With Other Plans

Suggested overall order: plan 28 first; then plans 15, 16, 17, 18, 20, 21, 22, 23, 26 and 27 in any order; then plan 19 (after 20), 25 (after 26), 29 (after 21 and 22), 30 and 31 (after 21); plan 24 last. Separately, plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

- **Lands after:**
  - plan 28 (build warnings CI gate), recommended. Once plan 28's CI gate is in, every later PR must build without warnings.
- **Lands before:** nothing.
- **No required order (whichever lands second rebases):**
  - plan 18 (recipe photo and rating): Both change `FoodRow`.
  - plan 18 (recipe photo and rating) and plan 19 (recipe import) and plan 31 (Foods and Weight inspectors): The recipe editor and the Foods list; if plan 17 or 18 lands before plan 31, the Foods inspector shows what it adds, otherwise plan 31 adds it.

- **Plan 18 (recipe photo and rating, #90)** also changes `FoodRow` (and the recipe editor). Neither depends on the other; whichever lands second rebases the row.
- **Plan 19 (recipe extraction, #89)** and **plan 31 (Foods and Weight inspectors, built on plan 21)** may change the recipe editor or show recipe details in a Mac inspector. If plan 31 lands first, the inspector for a flagged recipe should show the same warning; that is left to plan 31 or a follow-up, not added here.
- **Plan 23 (Add Food dialog, #86)** reworks the food picker. If the user answers yes to warning before logging, that work belongs with plan 23's picker.
- No overlap with plan 12 (logging reminders, PR #67).

### Change Log

- 2026-12-04: Created with st-create-plan, then refined with st-refine-plan, both in autonomous mode: the user was unavailable, so the approval gate was skipped and every clarification is marked Auto-resolved, Assumption or Open — needs user. Refinement listed which label edits make an amount stale (weight removed, serving renamed, basis switched), chose the live food's name for the warning, added the redraw-and-undo risk with a UI-test check, and dropped the helper's "or names" ambiguity.
- 2026-12-04: The user answered every "Open — needs user" row, choosing the recommended default each time; those rows are now marked **User**. The plan's scope is unchanged.
- 2026-12-04: Plan 21 was split into plans 21, 29, 30 and 31 (PR #126); references to plan 21 now point at the plan that holds that work.
- 2026-12-04: Added an "Ordering With Other Plans" section listing which plans this one lands before and after, from one dependency graph shared by plans 15 to 31.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: Stale ingredient rule in HealthCore] --> 002[Task 002: RecipeStore stale-ingredient helper]
    002 --> 003[Task 003: Foods row warning, seed, UI test, README]
```

### ✅ Phase 1: HealthCore rule
**Parallel Tasks:**
- ✔️ Task 001: Stale ingredient rule in HealthCore

### ✅ Phase 2: HealthStore helper
**Parallel Tasks:**
- ✔️ Task 002: RecipeStore stale-ingredient helper (depends on: 001)

### ✅ Phase 3: App
**Parallel Tasks:**
- ✔️ Task 003: Foods row warning, seed data, UI test and README (depends on: 002)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 3

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results
- HealthCore: `StaleIngredients.isStale(_:basis:servings:)`, the one rule for when an ingredient's stored amount no longer converts against its live food's label (deleted foods never are). Linux tests cover a lost serving weight, a renamed or removed serving, a basis switch and a deleted food.
- HealthStore: `RecipeStore.staleIngredients(of:)` lists a recipe's stale rows in order; `recalculate` keeps a row's snapshot through the same predicate. `RecipeStoreTests` covers stale, convertible, deleted and non-recipe cases, undo, and the fix by saving a serving amount.
- App: `StaleIngredientsWarning` (its own file, reusable by plan 31's inspector) adds "Check amount: <name>" with an orange warning icon under a flagged recipe's Foods row; `FoodRow` gains one line. `AmountForm` now starts from the first offered unit when the label can't convert the initial amount. The food form's serving weight field got an accessibility identifier for the UI test. README documents the flag.
- Tests: a `-seed-stale-recipe` seed, `testStaleIngredientIsFlaggedUntilFixed` (flag, editor, fix, Edit Food re-flag, macOS ⌘Z) and `testStaleIngredientDarkModeScreenshots`. All `RecipeTests` pass on the Mac VM on macOS and the iPhone 17 simulator with no Swift warnings; HealthStore `RecipeStoreTests` pass with `-warnings-as-errors`; HealthCore `swift test` passes on Linux.
- No schema, backup or sync change.

### Noteworthy Events
- Code review gate. The first call passed the wrong harness name (`claude-code`) and got a usage error; with `claude` it skipped, as expected in this environment, and a second identical call (made to capture the line) skipped the same way. Its JSON line:

{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. The shell command was blocked before it ran: Claude Code requires your approval before a shell command writes files in this workspace, even through output redirection.\n\nThis is the command I tried:\n\n```bash\nprintf 'strikethroo-readiness:0cc5c9d7-cbe7-4ab8-b3bd-c5731f69ffbd\\n' > strikethroo-readiness.txt\n```\n\nIt writes exactly that string plus one trailing newline (`\\n`). To proceed, approve the command when I re-run it, or add a Bash permission rule for writes in this directory. I can also check the file's bytes with `od -c` once it's created. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. The shell command was blocked before it ran: Claude Code requires your approval before a shell command writes files in this workspace, even through output redirection. This is the command I tried: ```bash printf 'strikethroo-readiness:0cc5c9d7-cbe7-4ab8-b3bd-c5731f69ffbd\\n' > strikethroo-readiness.txt ``` It writes exactly that string plus one trailing newline (`\\n`). To proceed, approve the command when I re-run it, or add a Bash permission rule for writes in this directory. I can also check the file's bytes with `od -c` once it's created. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}

- Code Review: Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. The shell command was blocked before it ran: Claude Code requires your approval before a shell command writes files in this workspace, even through output redirection. This is the command I tried: ```bash printf 'strikethroo-readiness:0cc5c9d7-cbe7-4ab8-b3bd-c5731f69ffbd\n' > strikethroo-readiness.txt ``` It writes exactly that string plus one trailing newline (`\n`). To proceed, approve the command when I re-run it, or add a Bash permission rule for writes in this directory. I can also check the file's bytes with `od -c` once it's created. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.
- Independent review (a fresh subagent on the cumulative diff) found no correctness bugs or CLAUDE.md violations. Acted on: (1) the predicted iPhone failure, confirmed on the Mac VM: seeding the stale recipe into `-seed-recipes` pushed "Tomato lentil soup" below the fold, so the stale recipe got its own `-seed-stale-recipe` seed; (2) the `food-attention-…` identifier is hidden by the row's combined accessibility element, so a comment now says it is for uncombined uses (plan 31's inspector), and the UI tests read the row's combined label. Ignored: (3) the `.accessibilityIdentifier("")` default on the other amount fields; harmless, and a conditional modifier would add view branching for no gain.
- Deviations from the plan: the warning's wording lives in the app, not HealthCore, because HealthCore has no user-facing strings. The stale recipe has its own seed rather than extending `seedRecipes`. "A deleted ingredient isn't flagged" and "a convertible recipe isn't flagged" are covered by `RecipeStoreTests` rather than the UI test.
- Tasks were executed directly by the plan agent rather than dispatched to sub-agents.

### Necessary follow-ups
- Plan 31 (Foods inspector) can show `StaleIngredientsWarning(recipe:)` for a selected recipe.
