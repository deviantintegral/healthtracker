---
id: 10
summary: "Recipes: build a Food from other Foods (including other recipes) with amounts, keep it recalculated when ingredients change, and log a portion of it"
created: 2026-12-03
---

# Plan: Recipes

## Original Work Order

> Recipes and combined foods. Plan 3 put recipes and composite foods out of scope. Today a Food comes only from a label. The user wants to build a recipe from Foods with amounts and log a portion of it. History must keep working: FoodEntries snapshot nutrition at log time.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| How does a recipe relate to the Foods it's made from? | User: a recipe **is a Food** with a list of ingredients (each a Food plus an amount). Its nutrition is recalculated when the recipe is saved and when any ingredient Food is edited. |
| How is "a portion" defined? | User: the recipe states how many servings it makes (required). An optional total cooked weight lets the user log by grams as well as by servings. |
| Can a recipe be an ingredient of another recipe? | User: **yes**, nested recipes are allowed, with loop detection. Editing a Food recalculates every recipe that contains it, directly or through nesting. |
| Where do recipes live in the UI? | User: in the existing Foods list, marked as recipes. Created from File > New Recipe and a Foods toolbar item, and edited in a sheet like the Food form. No new sidebar or tab section. |
| Backwards compatibility? | Settled by the work order: existing Foods and FoodEntries must keep working unchanged. The schema change is additive, so no other compatibility work is needed. |
| What happens to entries already logged when a recipe or an ingredient changes? | Settled by plan 3's design: nothing. A FoodEntry snapshots the recipe's name and nutrition at log time, exactly as for a label Food. |
| How is the overlap with plan 6 (quick logging) handled? | Coordinator: plan 6 covers recents, favourites, log again and copying a meal. This plan adds none of those. "Save a logged meal as a recipe" is left to a follow-up after both plans land. |
| An ingredient doesn't state a nutrient that others do. How does it count? (refinement) | User: keep the partial sum. The recipe Food stores a list of incomplete nutrients, and a FoodEntry copies that list when a portion is logged, so day totals still flag them. Both fields are additive in the next schema version. |
| How is iPad shown in the "demo ready" evidence when CI only runs an iPhone simulator? (refinement) | User: a shared CI step takes screenshots on an iPad simulator, only when app code changes. Add it if no earlier plan has added it yet. Screenshots are taken in light and dark mode. |
| What happens to a recipe when an ingredient Food is deleted? (refinement) | User: the recipe keeps the ingredient's snapshot, shows it as "Name (deleted)", and its nutrition doesn't change. |
| Is a recipe edited in the Food form? (refinement) | Auto-resolved, user accepted: no. Recipes open in the recipe editor, and their nutrition is read-only. Recipes have only the one "serving" size, with no extra named serving sizes. |
| Which code paths write Foods? (refinement) | Auto-resolved, user accepted: the Food form's save and the Foods list's delete. Both, plus the recipe editor, go through `RecipeStore`. |
| Keyboard shortcut for New Recipe? (refinement) | Auto-resolved, user accepted: ⇧⌘N. It is free in the current app (⌘N, ⌥⌘N, ⌘1–4, ⌘[, ⌘], ⇧⌘T) and not claimed by plans 6–8 (⌘D, ⇧⌘D, ⇧⌘L, ⇧⌘E, ⌥⇧⌘E, ⇧⌘M). New Food stays without a shortcut. |
| How are dark-mode screenshots taken? (refinement) | Auto-resolved, user accepted: `XCUIDevice.shared.appearance` on iOS, and the `-AppleInterfaceStyle Dark` launch argument on macOS. |
| Should recipes recalculate when an ingredient change arrives through iCloud? (refinement) | Auto-resolved, user accepted: no. That's out of scope and recorded as a risk. The editing device recalculates and syncs the results, and CloudKit is off by default. |

## Executive Summary

This plan lets the user build a recipe from Foods they already have, for example a chilli made from beans, beef, tomatoes and a spice mix, with an amount of each, say how many servings it makes, and log a portion of it like any other Food. Recipes can contain other recipes (a pizza that uses a dough recipe), and the app refuses any ingredient that would make a recipe contain itself.

A recipe is modelled as a `Food` with ingredients, not as a separate kind of thing. The recipe's nutrition is calculated from its ingredients and stored on the Food as an ordinary per-serving label. Everything downstream then works without change: Foods search, the Log's food picker, `FoodEntry.make` and its snapshot, daily totals, and plan 4's writing of each FoodEntry to Health. History stays correct because a logged portion is a normal FoodEntry snapshot. When an ingredient doesn't state a nutrient that others do, the recipe keeps the partial sum and records the nutrient as incomplete. Logged entries copy that record, so Today still flags it.

The arithmetic (summing scaled ingredients, dividing into servings and a per-serving weight, tracking which nutrients are incomplete) and the graph rules (loop detection, and the order in which a change propagates up through nested recipes) are pure Swift in HealthCore, tested on Linux. HealthStore adds an additive model for ingredients in the next schema version and one helper that every recipe and Food save goes through, so recalculation can't be skipped. The UI adds a recipe editor sheet to the Foods section, with Mac menu commands, undo and multiple windows, polished to the project's "demo ready" bar.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| A Food only comes from a label typed in (or scanned, plan 5) | A Food can also be a recipe: a list of ingredient Foods with amounts, a servings count and an optional cooked weight | The user cooks and wants to log home-made dishes |
| No way to combine Foods | Recipes may contain label Foods and other recipes, with loop detection | Nested recipes (sauces, doughs, spice mixes) are common |
| Food nutrients are typed in | A recipe's nutrients are derived from its ingredients and stored as a per-serving label; read-only in the UI | Logging, search, snapshots and Health writing keep working unchanged |
| Editing a Food changes only that Food | Editing a Food recalculates every recipe that contains it, directly or through nesting, in dependency order, in one undoable change | The user expects a recipe to reflect corrected ingredients |
| Logging offers servings, g or ml for label Foods | Logging a recipe offers servings, and grams when a cooked weight is set | Portion by bowl count or by weighing |
| File menu: New Meal, New Food, New Weight Entry | Adds File > New Recipe, and a New Recipe item in the Foods toolbar | Mac-assed: every feature has a menu command |

### Background

- Builds on plan 3: `Food` (label basis, serving sizes and nutrients stored as JSON), `FoodEntry` (snapshot of name, basis, serving sizes and label nutrients, with an optional link to its Food), `ServingScaler` and `EntryAmount` in HealthCore, `NutrientValues` (missing means unknown) and the Food form and amount picker in the app.
- Plans 4 and 5 each add a schema version before this one (plan 4: sync identifiers; plan 5: a Food thumbnail). This plan adds **the next schema version** after whichever is current when it runs, and does not hard-code a number. It must be rebased onto those plans' schema and migration plan.
- **CloudKit modelling rules** (CLAUDE.md, binding): no `@Attribute(.unique)`; every stored property optional or defaulted; every relationship optional with an inverse; no `.deny` delete rules; additive only.
- Plan 4 writes each FoodEntry to Health as one food correlation. A logged recipe portion is one FoodEntry, so it reaches Health as one entry named after the recipe. Nothing in plan 4 needs to change.
- Plan 6 (quick logging) works on FoodEntries and Meals. A logged recipe portion is an ordinary FoodEntry, so recents, favourites and "log again" from plan 6 apply to recipes without extra work. Neither plan depends on the other.
- Constraints: no SaaS or vendor servers, no paid Apple Developer account, no new dependencies.

## Architectural Approach

```mermaid
graph LR
  subgraph HealthCore["HealthCore (Foundation, Linux-tested)"]
    Calc[Recipe calculation: sum, per serving, incomplete nutrients]
    Graph[Recipe graph: loop check, update order]
    Scale[ServingScaler, existing]
  end
  subgraph HealthStore["HealthStore (SwiftData)"]
    Model["Next schema version: Food recipe fields + RecipeIngredient"]
    Helper[Recipe save and recalculation helper]
  end
  subgraph App["HealthTracker (SwiftUI)"]
    Foods[Foods list with recipe badge]
    Editor[Recipe editor sheet]
    Cmd[File > New Recipe, toolbar]
    Log[Log picker, unchanged path]
  end
  Calc --> Scale
  Helper --> Calc & Graph
  Helper --> Model
  Editor --> Helper
  Foods --> Helper
  Log --> Model
```

```mermaid
erDiagram
  Food ||--o{ RecipeIngredient : "ingredients (recipe side, cascade)"
  Food |o--o{ RecipeIngredient : "usedIn (ingredient side, nullify)"
  Food |o--o{ FoodEntry : "optional source link (existing)"
```

### Recipe Maths in HealthCore

**Objective**: Keep every recipe rule in pure Swift, tested on Linux.

- **Input value types**: an ingredient is described by the same values `FoodEntry` already snapshots (label basis, serving sizes, label nutrients) plus an `EntryAmount`. A recipe is its ingredients, a servings count (> 0) and an optional cooked weight in grams (> 0).
- **Calculation**: scale each ingredient with the existing `ServingScaler` and sum. The result is the recipe's total nutrients, its per-serving nutrients (total ÷ servings), and a label basis of one serving named "serving" whose gram weight is cooked weight ÷ servings when the cooked weight is set. That basis is what lets `ServingScaler` accept grams for a recipe and refuse them when there's no cooked weight, with no new scaling code.
- **Incomplete nutrients**: as with daily totals, a nutrient is incomplete when some ingredients state it and others don't. The known amounts are still summed (a partial sum), and the calculation returns the set of incomplete nutrients. An ingredient that is itself a recipe passes its own incomplete set upwards, so nesting is handled. Daily totals in HealthCore also treat an entry's stored incomplete set as incomplete for that day.
- **Errors**: an ingredient amount that can't be scaled (for example grams of a per-serving Food with no serving weight) is reported per ingredient, not guessed. The editor prevents saving it.
- **Graph rules**: given recipes and their ingredient links as plain identifiers:
  - *Loop check*: adding ingredient X to recipe R is refused when X is R or X contains R, directly or through nesting.
  - *Candidates*: the set of Foods that can be added to R (everything except R and recipes that contain R), used to filter the ingredient picker.
  - *Update order*: given a changed Food, every recipe that contains it directly or transitively, ordered so each recipe is recalculated after the recipes it contains (a topological order).
  - Both functions terminate and report an error if the stored data already contains a loop (possible when two devices edit concurrently before sync), instead of recursing forever.

### Model Changes in HealthStore (next schema version, additive)

**Objective**: Store recipes in a CloudKit-mirrorable shape without touching existing records.

- **`Food` gains**: a recipe servings count (optional; non-nil marks the Food as a recipe), an optional cooked weight in grams, an optional list of incomplete nutrients (JSON keyed by `Nutrient` raw values, like the nutrients themselves), and two relationships to the new `RecipeIngredient` model: `ingredients` (this Food's ingredients when it's a recipe, cascade delete) and `usedIn` (ingredient rows that point at this Food, nullify delete). Both relationships are optional with explicit inverses.
- **`RecipeIngredient` (new model)**: the amount (`EntryAmount`, stored as JSON like `FoodEntry`), an order index, the parent `recipe: Food?`, the `food: Food?` it refers to, and a snapshot of that Food's name, basis, serving sizes and label nutrients. The snapshot (including the ingredient's own incomplete list) is refreshed whenever the recipe is recalculated, and lets the recipe keep its nutrition if the ingredient Food is deleted: the link is nullified, the row stays, and the editor shows it as "Name (deleted)" (Clarifications, R3).
- **`FoodEntry` gains**: an optional list of incomplete nutrients, copied from the Food when the entry is logged, so a logged recipe portion keeps the flag. `DaySummary` passes it into HealthCore's daily totals, so Today marks those nutrients incomplete (Clarifications, R1). Label Foods and existing entries have no list, which means nothing is incomplete, as today.
- A recipe's computed per-serving nutrients and basis are written into the Food's existing `nutrients` and `labelBasis` fields, so every existing reader treats it as a per-serving Food. These are derived values cached on the Food (like a label), not daily totals, so the "never store totals" rule is unaffected.
- Lightweight migration only: all new fields are optional or defaulted and existing Foods are not recipes.
- **`RecipeStore` helper** (the only way to write recipes, documented in CLAUDE.md like `DailyActivityStore.upsert`):
  - Save a recipe (name, servings, cooked weight, ordered ingredients): runs the loop check, recalculates it, then recalculates every recipe that contains it in update order.
  - After any Food save or delete (label Foods included), recalculate the recipes that contain it in update order. The existing Food form's save and the Foods list's delete call this.
  - All writes in one call happen in one model-context change, so one Undo reverts the edit and the whole recalculation chain.
- Sync: recalculation runs on the device that made the edit and its results sync like any other edit. A device receiving an ingredient change through iCloud doesn't recalculate on its own in this plan (see Risks).

### Recipe UI

**Objective**: Make building and logging recipes native and pleasant on iPhone, iPad and Mac.

- **Foods list**: recipes appear with the other Foods, with a clear recipe marker (an SF Symbol and "Recipe · 4 servings") and are found by the same search. Deleting a recipe works like deleting a Food: logged entries keep their snapshots, and recipes that contained it keep it as a "Name (deleted)" ingredient. Opening a recipe always shows the recipe editor, never the label Food form.
- **Recipe editor** (sheet, opened by File > New Recipe, the Foods toolbar's New Recipe item, or editing a recipe): name, servings count, optional cooked weight in grams (matching the existing Food form's g/ml fields), and an ordered ingredient list. Adding an ingredient opens a searchable Food picker filtered to valid candidates (no loops), then the existing amount picker. Ingredients can be reordered, edited and removed (swipe on iOS, Delete key and context menu on Mac). A live summary shows energy per serving in the user's energy unit and the main nutrients, flags incomplete nutrients and unscalable ingredients, and the Save button is disabled until the recipe is valid.
- **Empty states**: an editor with no ingredients shows a real empty state ("Add ingredients to see nutrition per serving") with an Add Ingredient button, not a blank list. If the user has no Foods yet, the picker explains that and offers New Food.
- **Logging**: the Log's food picker is unchanged and lists recipes. The amount picker shows servings, and grams only when a cooked weight is set.
- **Viewing nutrition**: opening a recipe shows its per-serving nutrition read-only (it's derived), alongside the ingredients.
- **Today**: no layout change. Nutrients that are incomplete because of a recipe's incomplete list show the existing incomplete indicator.
- **Mac**: File > New Recipe with keyboard shortcut ⇧⌘N (checked against plans 6–8, see Clarifications), enabled when a window is focused. Editing in one window updates other windows' lists. Every save, ingredient change and delete is undoable through the editing window's undo manager, consistent with plan 3.
- **Demo ready**: every new or changed screen meets the POST_EXECUTION "demo ready" bar: real empty states, no placeholder or debug UI, correct on iPhone, iPad and Mac, in light and dark mode, with Dynamic Type and VoiceOver labels on the new controls.

### Tests

**Objective**: Lock down the maths, the graph rules and the persistence behaviour.

- **HealthCore (Linux)**: totals and per-serving values for mixed bases (per serving, per 100 g, per 100 ml); grams logging with and without a cooked weight; incomplete nutrients, including incompleteness passed up through a nested recipe and an entry's incomplete list reaching daily totals; unscalable ingredients; loop check (self, direct, transitive); candidate filtering; update order for chains and diamonds (a Food used by two recipes that are both used by a third); a stored loop reported as an error instead of hanging.
- **HealthStore (macOS CI)**: create a recipe and log it, and the entry snapshot matches the per-serving values and copies the incomplete list; edit an ingredient Food and every containing recipe (including a nested one) updates while the existing FoodEntry doesn't; delete an ingredient Food and the recipe keeps its nutrition through the snapshot; delete a recipe and its ingredient rows go but its logged entries stay; a loop is rejected; one undo reverts an edit and its recalculation chain; migration from the previous schema version keeps existing Foods and entries.
- **UI test (iOS Simulator and macOS)**: create two Foods, build a recipe from them, build a second recipe that contains the first, log one serving of the outer recipe and check Today's energy, then edit an ingredient and check the recipe's per-serving energy changes while the logged entry doesn't. Screenshots of the Foods list with recipes, the recipe editor (filled, empty state and with a "(deleted)" ingredient) and the Log, in light and dark mode on iPhone and Mac, plus a screen recording of the build-and-log flow.

### iPad Screenshots in CI

**Objective**: Produce the iPad half of the demo-ready evidence from CI, as the user chose (Clarifications, R2).

Add the shared iPad screenshot CI step if no earlier plan has added it yet. If one exists, only register this plan's screens with it. The step runs the screenshot UI tests on an iPad simulator, picked at run time like the iPhone one, in light and dark mode. It runs only when app code changes, using the existing `changes` job, and its images go into the existing `ui-media` artifact. Lint the workflow with `actionlint`.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Two relationships between `Food` and `RecipeIngredient`**: SwiftData needs unambiguous inverses, and CloudKit needs both optional.
    - **Mitigation**: Declare both inverses explicitly, test create/delete in HealthStore tests, and add "a recipe and its ingredients arrive intact" to the README's two-device sync checklist.
- **Loops created by concurrent edits on two devices**: each device's check passes, but after sync R1 contains R2 and R2 contains R1.
    - **Mitigation**: The graph functions detect stored loops and return an error. Recalculation stops for the affected recipes and the editor shows the problem so the user can remove an ingredient. Nothing recurses forever.
- **Stale recipes after sync**: an ingredient edited on another device recalculates its recipes there, but two devices editing different levels at once could leave a recipe computed from an old ingredient.
    - **Mitigation**: Recalculation is idempotent, and opening and saving a recipe recalculates it. A background recalculation on sync is left out of scope to keep the plan small.
- **Floating-point drift**: values are repeatedly scaled and divided.
    - **Mitigation**: Recalculate from the ingredients each time instead of adjusting cached values, and test with tolerances.
</details>

<details>
<summary>Implementation Risks</summary>

- **Rebasing onto plans 4 and 5**: both add schema versions and touch `Food`.
    - **Mitigation**: Run after they merge, and add the next schema version on top of the current one.
- **Another plan adds the iPad screenshot step at the same time**: plans 6–9 may also need iPad evidence.
    - **Mitigation**: Check `ci.yml` before starting, reuse any existing step, and keep the step generic (not specific to recipes) so others can reuse it.
- **CI time**: an extra simulator run adds minutes.
    - **Mitigation**: Run it only when app code changes, after the iPhone tests. The repository is public, so macOS runner minutes are free.
- **Food form save paths that skip recalculation**: a save that bypasses the helper would leave recipes stale.
    - **Mitigation**: Route every Food save and delete through `RecipeStore`, test it, and document the rule in CLAUDE.md.
- **Apple code unverifiable on Linux**: models and UI only build on CI or a Mac.
    - **Mitigation**: Keep the maths and graph logic in HealthCore, push early and check CI.
</details>

## Success Criteria

### Primary Success Criteria

1. `swift test` in `Packages/HealthCore` passes on Linux and covers recipe totals, per-serving values, cooked-weight grams, incomplete nutrients, unscalable ingredients, loop checks, candidate filtering and update order (chains, diamonds and stored loops).
2. HealthStore tests pass on macOS CI and cover recipe creation and logging (including copying the incomplete list to the entry), nested recalculation after an ingredient edit, deletion of ingredients and recipes, loop rejection, single-step undo of an edit and its chain, and migration from the previous schema version.
3. The schema change is one new `VersionedSchema` listed in `HealthStoreMigrationPlan`, purely additive, and satisfies the CloudKit rules (no unique attributes, optional or defaulted properties, optional relationships with inverses, no `.deny`).
4. Logging a recipe portion produces an ordinary FoodEntry whose snapshot doesn't change when the recipe or its ingredients are later edited or deleted.
5. On macOS, File > New Recipe (⇧⌘N) and the Foods toolbar item open the recipe editor in the focused window; edits are undoable; two windows stay in sync.
6. Every new or changed screen is demo ready: real empty states, no placeholder or debug UI, and correct on iPhone, iPad and Mac in light and dark mode. Screenshots of each (both modes, all three devices) and a recording of the build-and-log flow come from the UI test via CI and are embedded in the PR description. The iPad screenshots come from the shared iPad CI step, which runs only when app code changes.
7. A deleted ingredient stays in its recipe as "Name (deleted)" with unchanged nutrition. A nutrient that's incomplete in a recipe shows as incomplete on Today after a portion is logged.
8. No new dependencies, servers or entitlements.

## Self Validation

1. On Linux, run `swift test` in `Packages/HealthCore`; confirm exit code 0 and that test names cover each area in Success Criterion 1.
2. Run `grep -rnE 'import (SwiftUI|UIKit|AppKit|HealthKit|SwiftData)' Packages/HealthCore` and confirm no matches. Run `grep -rnE 'import (SwiftUI|UIKit|AppKit)' Packages/HealthStore` and confirm no matches.
3. Run `grep -rnE '@Attribute\(\.unique|deleteRule: \.deny' Packages/HealthStore` and confirm no matches. Read the new schema version and the migration plan and confirm the change is additive and the new version is listed.
4. Grep the app for writes to `Food` (`modelContext.insert`, `delete`, and Food form saves) and confirm each goes through `RecipeStore`.
5. Run `actionlint .github/workflows/ci.yml` and confirm there are no findings. Confirm the iPad step is skipped for a docs-only change and runs for an app change.
6. Push the branch, watch CI with `gh run watch`, and on failure read `gh run view --log-failed`. Download the `ui-media` artifact and look at every screenshot: check light and dark mode on iPhone, iPad and Mac, the empty states, and that no placeholder or debug UI appears. Watch the recording to confirm the recipe is built, logged and edited as described. Embed the media in the PR per POST_EXECUTION.
7. State in the PR that CloudKit mirroring of recipes is unverified until sync is enabled, and that Mac keyboard shortcuts and multi-window behaviour are verified only by the UI test unless checked on a real Mac.

## Documentation

Yes:

- **README.md**: add recipes to the "Data model" section (a recipe is a Food with ingredients; derived per-serving nutrition; nested recipes and loop detection; snapshots keep history) and add a recipe step to the two-device sync checklist.
- **README.md CI section**: describe the shared iPad screenshot step, if this plan adds it.
- **CLAUDE.md**: add a convention that Food and recipe writes go through `RecipeStore` so containing recipes are recalculated, and that recipe maths and graph rules live in HealthCore.

## Resource Requirements

### Development Skills

SwiftData relationships under CloudKit constraints and schema migration; graph algorithms (cycle detection, topological ordering); Swift Testing and XCUITest; SwiftUI lists, sheets, search, reordering and Mac commands.

### Technical Infrastructure

Apple frameworks only. No new dependencies. Existing CI, which already exports UI test screenshots and recordings.

## Integration Strategy

- **Plan 4 (HealthKit)**: a logged recipe is one FoodEntry and is written to Health as one food correlation named after the recipe. No change to plan 4.
- **Plan 5 (label scanning)**: scanned Foods are ordinary Foods and can be recipe ingredients. Recipes have no thumbnail of their own in this plan.
- **Plan 6 (quick logging)**: recents, favourites and "log again" operate on FoodEntries, so they cover recipes. "Save a logged meal as a recipe" overlaps both plans and is a follow-up.

## Notes

- Out of scope: importing recipes from the web or any server; saving a logged meal as a recipe; recents and favourites (plan 6); scaling a recipe to a different number of servings; cooking instructions, photos and tags; ingredient-level writing to Health; recalculating recipes automatically when ingredient changes arrive through sync; converting an existing label Food into a recipe or back.
- Incomplete nutrients: `NutrientValues` records only known amounts, so the stored per-serving values are partial sums. The separate incomplete list on the Food, copied to each FoodEntry, records which of them are partial.

### Change Log

- 2026-12-03: Refined (one round). Stored incomplete nutrients on recipe Foods and FoodEntries so day totals keep the flag. Defined a deleted ingredient's "(deleted)" behaviour. Added the shared iPad screenshot CI step (light and dark mode, app changes only). Checked ⇧⌘N against plans 6–8. Recipes always open in the recipe editor. Named the Food write paths that go through `RecipeStore`.

## Task Dependency Diagram

```mermaid
graph TD
    001[Task 001: Recipe maths and graph in HealthCore] --> 002[Task 002: SchemaV6 and undo]
    001 --> 003[Task 003: RecipeStore]
    002 --> 003
    003 --> 004[Task 004: Recipe UI]
    003 --> 006[Task 006: Document recipes]
    004 --> 005[Task 005: UI tests and iPad CI]
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Recipe rules
**Parallel Tasks:**
- ✔️ Task 001: Recipe maths and graph rules in HealthCore

### ✅ Phase 2: Schema
**Parallel Tasks:**
- ✔️ Task 002: SchemaV6, RecipeIngredient and undo (depends on: 001)

### ✅ Phase 3: Store
**Parallel Tasks:**
- ✔️ Task 003: RecipeStore save, recalculate and delete (depends on: 001, 002)

### ✅ Phase 4: UI and docs
**Parallel Tasks:**
- ✔️ Task 004: Recipe editor, Foods integration and File > New Recipe (depends on: 003)
- ✔️ Task 006: Document recipes (depends on: 003)

### ✅ Phase 5: UI tests
**Parallel Tasks:**
- ✔️ Task 005: Recipe UI test, screenshots and iPad CI registration (depends on: 004)

### Post-phase Actions

### Execution Summary
- Total Phases: 5
- Total Tasks: 6


## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-04

### Results
Recipes are Foods with servings, an optional cooked weight and ordered `RecipeIngredient` rows. Per-serving nutrition (with incomplete nutrients marked "≥") is calculated by HealthCore's `RecipeCalculator` and stored in the Food's ordinary label fields, so logging, snapshots, backups and Health treat a recipe like any food. Recipes nest; `RecipeGraph` refuses loops and orders recalculation. `RecipeStore` is the only write path for recipes and Food saves and deletes, and recalculates containing recipes in one undoable edit. Deleted ingredients stay as "(deleted)" rows with their snapshot.

`SchemaV6` (V2–V5 kept, lightweight V5→V6 stage) follows the CloudKit rules. Undo coverage, backup export and restore (optional fields, format version 1, ingredient links remapped) and `docs/backup-format.md` cover recipes. Merge Foods (plan 8) repoints ingredients, recalculates and refuses merges that would make a recipe contain itself; Update Existing recalculates; recipes are never duplicate candidates.

The app has a recipe editor, a loop-free ingredient picker, recipe rows in Foods, File > New Recipe (⇧⌘N, no clashes) and recipe logging in servings or grams. `RecipeTests` runs on macOS, iPhone and iPad, with light and dark screenshots. HealthCore: 131 tests pass on Linux. CI run 47394427921 is green on every job.

### Noteworthy Events
- Review gate JSON line, verbatim (Code Review: Failed, no certified review):

  ```json
  {"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create the file. The shell command was blocked before it ran: Claude Code requires approval before a command writes files in this workspace, and that approval wasn't given.\n\nThis is the command I tried:\n\n```bash\nprintf 'strikethroo-readiness:574bf62e-4c90-4f4c-8bd1-a2c4308d39d0\\n' > strikethroo-readiness.txt\n```\n\n`printf` turns the `\\n` into a single newline byte, so the file would hold exactly the content you specified. To go ahead, approve the write when prompted (or allow it in your permission settings) and I'll run it again and check the bytes. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create the file. The shell command was blocked before it ran: Claude Code requires approval before a command writes files in this workspace, and that approval wasn't given. This is the command I tried: ```bash printf 'strikethroo-readiness:574bf62e-4c90-4f4c-8bd1-a2c4308d39d0\\n' > strikethroo-readiness.txt ``` `printf` turns the `\\n` into a single newline byte, so the file would hold exactly the content you specified. To go ahead, approve the write when prompted (or allow it in your permission settings) and I'll run it again and check the bytes. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
  ```

  No findings were produced, so none were acted on. The review is uncertified, not clean. A separate independent review (a fresh subagent given the diff) found five issues: four were fixed with tests (a stored loop blocking recalculation, a food deleted mid-edit, undo re-linking the wrong row, a test reading a stale context), and one is a follow-up (below).
- main was merged in several times (plans 7, 8 and 9, #54 parallel CI, #55 test retries, #57, #58, #59, #60, #63). Plan 7 added recipe backup coverage; plan 8 needed ingredient repointing and loop refusal in Merge Foods.
- UI test problems on CI, each root-caused: the macOS sheet's bottom bar sat under the Dock on the 768-pt runner screen (the editor's frame was shrunk); iOS `LabeledContent` folds its label into the value; the iPad form loads rows lazily and the keyboard covers them; and on iPad the Foods toolbar overflows into More, hiding New Recipe and Scan Label (a shared `pressToolbarButton` helper now looks there).
- A plan 8 merge change didn't compile (`FoodMerge` captured `self` before initialisation); caught by CI run 47357190933 and fixed.

### Necessary follow-ups
- A recipe ingredient whose food's new label can't convert its amount keeps its old snapshot silently; only the editor shows it. Consider a "needs attention" marker on the recipe's Foods row.
- CloudKit mirroring of recipes, real devices and a physical Mac, two Mac windows editing one recipe, large Dynamic Type and VoiceOver are unverified.
