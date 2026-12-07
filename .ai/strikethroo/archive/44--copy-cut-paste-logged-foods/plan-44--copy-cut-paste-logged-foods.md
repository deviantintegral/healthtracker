---
id: 44
summary: "Copy and cut logged foods from their context menu, and paste foods or a copied meal into any meal through that meal's menu or a food's menu, replacing the Log toolbar's Paste Meal button"
created: 2026-12-06
---

# Plan: Copy, Cut and Paste Logged Foods

## Original Work Order

> **#193: Add copy and cut to the context menu for logged foods, so they can be pasted into other meals or days**
>
> (No body.)
>
> **#114: Paste should come out of the toolbar and go down into the three-dot menus**
>
> This would let you copy a meal from lunch and paste it into dinner.

(Neither issue has comments. They touch the same clipboard and menus, so one plan covers both.)

## Plan Clarifications

The plan was first written in autonomous mode. The user answered its open questions on 2026-12-06 (rows marked **User (2026-12-06)**). Every other row says where its answer came from.

| Question | Answer |
| --- | --- |
| What does Cut do to the cut entries? | **User (2026-12-06): move when pasted.** Cut only marks the entries: the clipboard holds them as cut, and the rows show dimmed. Paste *moves* them into the target meal. They stay the same entries, keeping their snapshot, logged time and Health samples, and their Health sync version is bumped, as Siri's `FoodEntry.move` does. Nothing changes if the user never pastes. |
| Is the clipboard the system pasteboard? | Auto-resolved from `MealClipboard` and README "Quick logging": no. It stays in the app, holding only identifiers, shared by its windows, so iOS never asks to allow pasting and foods can't be pasted into other apps. It now holds either a meal or a set of entries, and whether they were copied or cut. |
| Where do Copy and Cut appear for entries? | From #193: in a logged food's context menu (long-press on iPhone and iPad, right-click on the Mac), next to Log Again Today. There are two such menus, and both get the items: the single-row `.contextMenu` in `MealSection.entryRow` (where rows can't be selected: iPhone, and iPad in compact width) and the selection menu `menu(_:)` of `selectableList` (iPad in regular width and the Mac). With several entries selected, they act on all of them. Copy Meal stays in the meal's three-dot menu. |
| Is there a Cut Meal? | **User (2026-12-06): no.** Cut is for foods only. To move a whole meal, select its foods and cut them (iPad and Mac), or edit the meal's time. |
| Where does Paste appear? | From #114: in every meal's three-dot menu ("Paste", disabled when nothing pasteable is on the clipboard), including an empty meal's menu (the Log's UI-only meals). **User (2026-12-06):** also in a logged food's own context menu, in both places named above, where it pastes into that food's meal. In the selection menu it is enabled only when the chosen entries are all in one meal. The Log toolbar's Paste Meal button is removed. |
| What does Paste into a meal do? | From #114 ("copy a meal from lunch and paste it into dinner"): it adds the clipboard's foods to *that* meal, keeping the meal's own type, time and note. A copied meal pastes its entries; copied entries paste themselves. Copies are re-logged through `FoodEntry.relog` (current label, else the old snapshot), in their original order, after the meal's existing entries. Pasting into an empty meal stores the `Meal` together with its first entry (the `EntryForm` rule in CLAUDE.md), with the empty meal's time. |
| Where do moved (cut) entries go in the target meal's order? | **User (2026-12-06): by their original logged time, with no schema change.** Moved foods keep their logged time (`createdAt`), so Recents and Siri's food matching (which read `createdAt` as "last logged") are unaffected. `Meal.sortedEntries` is unchanged (it sorts by `createdAt`, and `FoodEntry` has no other ordering field), so a moved food sorts among the target meal's foods by when it was first logged, and may land before them. Pasted *copies* still come after the existing foods, because `FoodEntry.relog` gives them a new `createdAt`. |
| What happens to the clipboard after Paste? | Assumption, following Finder: copied foods stay on the clipboard and can be pasted again; cut foods are cleared after they are pasted once. |
| How do the Mac's Edit menu items change? | Assumption, following CLAUDE.md's "Mac-assed" rule and the existing `MealPasteboardCommands` (which explains why the items sit before the system's Cut, Copy and Paste): **Copy** (⌘C) and **Cut** (⌘X) act on the selected entries; Copy acts on a selected meal header when no entries are selected. **Paste** (⌘V) pastes into the selected meal (a meal header, or entries all in one meal). Titles say what they act on ("Copy Meal", "Copy 2 Foods", "Cut Food", "Paste"). Each has its shortcut only while enabled, so text fields keep ⌘C, ⌘X and ⌘V, as today. **Behaviour change:** today ⌘C with foods selected in one meal copies that whole meal (`selectedMeal` in `LogView.mealPasteboard`); now it copies only the selected foods. To copy the whole meal, select its header or use Copy Meal. |
| What does ⌘V do with nothing selected? | **User (2026-12-06): it is disabled.** The old "paste the meal onto the shown day" is now done by selecting (or opening the menu of) that day's meal of the type wanted. |
| Can foods be pasted into another day? | From #193 ("other meals or days"): yes. The clipboard is shared across days and windows; go to the other day and use Paste on one of its meals (an empty meal included) or one of its foods. |
| What happens to `Meal.paste(onto:)`? | Auto-resolved: once the toolbar button is gone it has no app callers (only `LogView`'s toolbar paste and HealthStore's `QuickLoggingTests` use it). It is replaced by `Meal.paste(_:)`, which re-logs source entries into this meal, so CLAUDE.md's helper name stays. `PasteRule.timestamp` stays, because Siri's target uses it. |
| Are the pasted entries a new undoable change? | Auto-resolved from CLAUDE.md ("make user edits through `ModelContext.edit(undoManager:_:)`"): yes. Paste is one undoable change ("Paste"); for cut foods it is "Move". Copy and Cut themselves change no data, so they aren't undoable. |
| Does this change Health sync? | Auto-resolved from CLAUDE.md's Health rules: copied foods become new entries with new sync identifiers (as Paste Meal does today). Moved entries keep their identifiers and their `healthSyncVersion` is bumped, because Health stores the meal time on the samples. A source meal left empty by a move is deleted, as `FoodEntry.move` does. |
| What happens if a copied or cut food was deleted before Paste? | Assumption: it is skipped. If nothing on the clipboard still exists, Paste is disabled. |
| Is backwards compatibility needed? | Auto-resolved: no stored data changes. No schema, backup or Health format change (User (2026-12-06): no schema change). |
| Who can act on several entries at once? | Auto-resolved from `LogView`: multi-selection exists only where the inspector is available (iPad in regular width and the Mac, `selectableList`). On iPhone, Copy, Cut and Paste act on the long-pressed food. |
| What does Paste do with cut entries already in the target meal? | Assumption: they are left where they are (`FoodEntry.move` already skips a move into the same meal); the rest move, and the clipboard clears. |
| Which existing UI tests change? | Auto-resolved: `QuickLoggingTests.testRecentsLogAgainCopyPasteAndFavourites` and `testMacMenuCommandsAndShortcuts` use `meal-copy` and the toolbar's `log-paste-meal`; both are updated, so CI runs their evidence tests without the `ui-evidence` label. |

## Executive Summary

Today the Log can copy a whole meal (Copy Meal in its three-dot menu) and paste it as a new meal on the shown day from a toolbar button. A single food can't be copied, nothing can be cut, and a copied lunch can't be added to dinner.

This plan adds Copy, Cut and Paste to a logged food's context menu, and moves Paste from the toolbar into each meal's three-dot menu. Paste adds the copied foods (or the copied meal's foods) to that meal, on any day, after its existing foods. On the Mac, Edit > Copy, Cut and Paste (⌘C, ⌘X, ⌘V) do the same for the selection. Copies go through the existing re-log rule. Cut foods are moved when pasted, so they keep their logged time and Health samples, and sort among the target's foods by that time. No Cut Meal, and no schema change.

The rules (what is on the clipboard, what Paste targets, which entries survive) are small HealthCore functions tested on Linux; the writes are HealthStore helpers next to `FoodEntry.relog` and `FoodEntry.move`; the menus are SwiftUI, verified in CI.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Only a whole meal can be copied (Copy Meal). | A logged food, or several selected, can be copied or cut from the context menu. | #193. |
| Paste Meal is a Log toolbar button that adds a new meal at the copied meal's time. | Paste is in each meal's three-dot menu (empty meals too) and each food's context menu, and adds the foods to that meal. The toolbar button is gone. | #114; user answer. |
| The clipboard holds one meal. | It holds a meal or a set of entries, copied or cut. | Needed for #193. |
| Mac: Edit > Copy Meal (⌘C) and Paste Meal (⌘V); ⌘C on foods copies their whole meal. | Edit > Copy, Cut and Paste for the Log selection (⌘C, ⌘X, ⌘V); ⌘C on foods copies those foods. | Mac-assed rule: every feature has menu commands. |

### Background

- `MealClipboard` (`HealthTracker/Log/QuickLogCommands.swift`) is an in-memory, app-wide holder of a meal's `PersistentIdentifier`. `MealPasteboardCommands` explains at length why its items come before the system's pasteboard group and only have a shortcut while enabled; keep that structure.
- `Meal.paste(onto:)` and `relogEntries(into:)` (`Packages/HealthStore/Sources/HealthStore/QuickLogging.swift`) already re-log a meal's entries with `FoodEntry.relog`. `FoodEntry.move(to:)` (`SpokenLogging.swift`) moves an entry between meals, bumps its sync version, skips a move into its own meal and deletes an emptied source meal.
- `Meal.sortedEntries` (`SchemaV11.swift`) sorts by `createdAt` and stays unchanged; `DaySummary`, `relogEntries` and the Log use it.
- `createdAt` is also the "last logged" time for Recents (`FoodEntry.recentHistory`, `loggedFoodUse`) and Siri (`Food.spokenCandidates`), and the window that `TodayView` and `TrendsView` use for their entry refresh queries. Moved entries keep it.
- `PasteRule.timestamp` (HealthCore) is used by the toolbar paste and Siri's target; it stays for Siri.
- `EmptyMealSection`'s doc comment says an empty meal's menu has only Edit Meal…; it changes with this plan.
- Issue #192 / plan 45 (drag logged foods between meals) uses the same move helper; see Notes.

## Architectural Approach

```mermaid
flowchart LR
    A[Food context menu: Copy / Cut] --> C[(LogClipboard: meal or entries, copied or cut)]
    B[Meal menu: Copy Meal] --> C
    E[Mac Edit menu ⌘C ⌘X ⌘V] --> C
    C --> D[Meal menu or food menu: Paste]
    D --> F{copied or cut?}
    F -- copied --> G[Meal.paste: FoodEntry.relog into meal]
    F -- cut --> H[Meal.moveIn: FoodEntry move body, createdAt kept]
```

### Clipboard Rules (HealthCore)

**Objective**: keep the decisions testable on Linux.

A small value type in `QuickLogging` describes the clipboard's content generically over an identifier (a meal, or an ordered list of entries; copied or cut), as `MealSlot` and `LogAgainRule` already are. Functions decide: which entries a paste uses (a meal's entries in order, or the copied entries in their Log order, skipping missing ones); whether Paste is enabled; whether the clipboard clears after a paste (cut only); the Paste target of a selection (one meal, or none when it spans meals or is empty); and the Mac menu titles' counts. No SwiftData.

### Store Helpers (HealthStore)

**Objective**: one place for each write, as CLAUDE.md requires.

- `Meal.paste(_:)` replaces `Meal.paste(onto:)`: it re-logs a list of source entries into this existing meal, through the existing private `relogEntries` path generalised to take entries, so the snapshot rule stays in `FoodEntry.relog`. Update its HealthStore tests.
- `Meal.moveIn(_:)` (name to taste) moves entries into this meal. It shares `FoodEntry.move`'s body (sync version bump, a move into the same meal skipped, emptied source meal deleted) and leaves `createdAt` alone, so moved entries sort by their original logged time. Siri's `move(to: SpokenLogTarget)` calls the same shared body and keeps its current behaviour.
- Pasting into an empty meal: a helper that inserts the `Meal` with the empty meal's time and type and then pastes or moves into it, in the same edit, so the meal is never stored empty.
- All called inside `ModelContext.edit(undoManager:_:)`, with action names "Paste" or "Move".

### Log UI (App)

**Objective**: the menus the issues and the user's answers ask for.

- Rename `MealClipboard` to a Log clipboard holding the HealthCore value; still identifiers only, still app-wide.
- Food context menus, in both places (the single-row `.contextMenu` in `MealSection.entryRow` and the selection menu `menu(_:)`): Copy, Cut and Paste, after Log Again Today. Paste targets the food's meal; in the selection menu it is disabled unless all chosen entries are in one meal. Cut entries show dimmed until pasted or the clipboard changes.
- Meal three-dot menu (`MealSection` and `EmptyMealSection`): Paste, after Copy Meal (an empty meal has no Copy Meal), disabled when nothing pasteable is on the clipboard. Update `EmptyMealSection`'s doc comment.
- Remove the toolbar's Paste Meal button (`log-paste-meal`) and update the two `QuickLoggingTests` that use it.
- Mac: `MealPasteboardCommands` gains Cut and retitles its items; the focused value carries copy, cut and paste closures for the window's selection. ⌘V is disabled with nothing selected.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **⌘X, ⌘C, ⌘V taken from text fields**: the comment in `MealPasteboardCommands` records how this broke before.
    - **Mitigation**: keep the same structure (items before `.pasteboard`, shortcut only while enabled, withheld while a sheet or inspector field is active) and extend the existing Mac UI test that types into a text field.
- **Moving entries breaks Health sync**: a moved entry's samples carry the old meal time.
    - **Mitigation**: reuse `FoodEntry.move`'s body, which bumps `healthSyncVersion`; a HealthStore test asserts the bump and the emptied-meal deletion.
- **Today and Trends don't refresh after a move into their days**: their `@Query`s on entries filter by `createdAt >= since` only to trigger a refresh. A food cut from an older day and pasted into today keeps its old `createdAt`, so it isn't in that window. The counts that `TodayView.refreshedSummary` reads may not change.
    - **Mitigation**: include the shown meals' entry identifiers in Today's and Trends' refresh tokens (a view-only change, no schema change). A UI test cuts a food from an earlier day, pastes it into today, and checks Today's total.
</details>

<details>
<summary>Implementation Risks</summary>

- **Overlap with #192 / plan 45 (drag between meals)**: both need moving entries into a meal, and plan 45 currently says the helper renews `createdAt`.
    - **Mitigation**: the move helper here (keeping `createdAt`) is the one plan 45 uses; plan 45's text needs the same correction. Whichever lands second reuses it.
- **Mac ⌘C behaviour change**: users who select foods and press ⌘C today get the whole meal.
    - **Mitigation**: README states the change; Copy Meal and a selected header still copy the whole meal.
</details>

## Success Criteria

### Primary Success Criteria

1. A logged food's context menu (both the single-row and the selection menu) has Copy, Cut and Paste; with several entries selected, Copy and Cut act on all of them, and Paste pastes into their meal when they are all in one.
2. Every meal's three-dot menu, empty meals included, has Paste. Paste adds the copied foods, or a copied meal's foods, to that meal on any day, after its existing foods, keeping the meal's type, time and note. The toolbar Paste Meal button is gone. There is no Cut Meal.
3. Pasting cut foods moves them: they stay the same entries, keep their `createdAt` (Recents and Siri unchanged, and they sort among the target's foods by it), have their sync version bumped, and an emptied source meal is deleted. The clipboard then clears. Copied foods can be pasted repeatedly. No schema change.
4. Each paste is one undoable change, and Undo restores the previous state exactly.
5. On the Mac, Edit > Copy, Cut and Paste (⌘C, ⌘X, ⌘V) work on the Log selection, ⌘V is disabled with nothing selected, and ⌘C, ⌘X and ⌘V still edit text in fields and sheets.
6. Today's total updates at once when a food from an earlier day is pasted into today.
7. `swift test` passes in `Packages/HealthCore` with the new clipboard rule tests; HealthStore and UI tests pass in CI.
8. Screenshots of the food context menu (with Copy, Cut and Paste), a dimmed cut row, the meal menu with Paste, an empty meal's menu with Paste, and the Mac Edit menu, on iPhone, iPad and macOS in light and dark mode, are in the PR and meet Demo Readiness. A recording from numbered screenshots shows: copy lunch, paste into dinner; and cut a food, paste it on another day.

## Self Validation

1. Run `swift test` in `Packages/HealthCore`. Confirm the clipboard rule tests cover a copied meal, copied entries in Log order, a cut set, missing entries skipped, an empty result disabling Paste, a selection spanning meals giving no Paste target, and clearing after a cut paste.
2. Run the HealthStore tests (CI, or `scripts/mac-vm/run.sh packages`). Confirm tests for: `Meal.paste(_:)` into an existing meal (snapshot rule, order after existing entries); pasting into a new meal from an empty meal (meal and entries in one edit); moving cut entries (same identifiers, `createdAt` unchanged so they sort by their original time, `healthSyncVersion` + 1, emptied source meal deleted); Siri's move unchanged; Undo of each.
3. Run `scripts/mac-vm/run.sh build`, then the changed UI tests with `-only-testing:` on macOS and iOS. Cover: copy a lunch meal and paste it into dinner (dinner gains lunch's foods, lunch unchanged); copy a food and paste from another food's menu; cut one food and paste it into another day's breakfast (it leaves the source and keeps its logged time); cut a food from an earlier day, paste into today, and check Today's total; copy one food and paste twice; Undo; on the Mac, ⌘C, ⌘X and ⌘V on the selection, ⌘V disabled with nothing selected, and all three in a text field.
4. Attach the screenshots listed in Success Criteria 8 as XCUITest attachments (evidence tests named `testEvidence…`, colour scheme switched with `setAppearance(_:in:)`), seeded with a realistic day (breakfast, lunch and dinner with named foods, plus an earlier day). Make the flow recording from numbered screenshots. The changed test class is `QuickLoggingTests`, so CI runs its evidence tests without the `ui-evidence` label.
5. Check each screenshot against Demo Readiness: long food names in menus, dimmed cut rows readable in dark mode, disabled Paste with an empty clipboard, VoiceOver labels on the new items.

## Documentation

This plan updates documentation and CLAUDE.md (POST_PLAN question):

- README.md, "Quick logging": replace the "Copy and paste a meal" bullet with Copy and Cut on foods, Copy Meal, and Paste in a meal's or a food's menu (copies go after that meal's foods, any day; cut foods move, keep their logged time and sort by it). Update the Mac bullet: ⌘C, ⌘X and ⌘V; ⌘C with foods selected now copies those foods, not their whole meal; ⌘V needs a selected meal.
- CLAUDE.md: in the re-logging rule, replace `Meal.paste` with `Meal.paste(_:)` and add the move helper (`Meal.moveIn`) as the only way to paste or move entries into a meal. Say the clipboard rules live in HealthCore's `QuickLogging`, and that a move keeps `createdAt` (Recents and Siri read it).

## Resource Requirements

### Development Skills

SwiftUI menus, context menus and `Commands`; SwiftData and the project's `ModelContext.edit` undo pattern; XCUITest on iOS and macOS.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or a Mac VM), Swift on Linux for HealthCore. No new dependencies.

## Integration Strategy

One PR. Land the HealthCore rules first, then the HealthStore helpers, then the UI. Each step keeps the existing tests passing. No stored data changes, so nothing needs migrating.

## Notes

### Ordering With Other Plans

- **#192 / plan 45 (drag logged foods between meals)**: shares the move helper. No required order, but plan 45 says the helper renews `createdAt`; it needs refining to keep `createdAt`, as here.
- Plan 24 (UI text review): if it lands first, its rules apply to the new menu titles.

### Out of Scope

Cut Meal (user, 2026-12-06); pasting into other apps or from them; reordering foods within a meal; drag and drop (#192).

## Change Log

- 2026-12-06: Created in autonomous mode from #193 and #114. One Open row (what Cut does).
- 2026-12-06: Refined (autonomous baseline review). Moved entries now follow the target meal's existing entries (new `createdAt`); stated that multi-selection is iPad and Mac only; cut entries already in the target stay put; named the two UI tests that change.
- 2026-12-06: Refined with the user's answers (interactive). Cut moves entries when pasted; no Cut Meal; ⌘V disabled with nothing selected; Paste added to food context menus (both the single-row and the selection menu). Moved foods keep `createdAt` and sort among the target meal's foods by it, with no schema change (`Meal.sortedEntries` unchanged; pasted copies still come after, as relog gives them a new `createdAt`); the earlier "renew `createdAt`" refinement is dropped. `Meal.paste(onto:)` is replaced by `Meal.paste(_:)` and CLAUDE.md updated to match. Stated the Mac ⌘C behaviour change, the stale `EmptyMealSection` comment, and the Today/Trends refresh risk for moved entries. Refreshed the summary, architecture, risks, success criteria, self validation and documentation.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 01: HealthCore clipboard rules] --> 003[Task 03: Log menus and Mac commands]
    002[Task 02: HealthStore paste and move helpers] --> 003
    003 --> 004[Task 04: UI tests and docs]
```

### ✅ Phase 1: Rules and Store Helpers
**Parallel Tasks:**
- ✔️ Task 01: HealthCore clipboard rules
- ✔️ Task 02: HealthStore paste and move helpers

### ✅ Phase 2: Log UI
**Parallel Tasks:**
- ✔️ Task 03: Log menus, clipboard and Mac Edit commands (depends on: 01, 02)

### ✅ Phase 3: Verification and Documentation
**Parallel Tasks:**
- ✔️ Task 04: UI tests, evidence and documentation (depends on: 03)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 4

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-06

### Results

- HealthCore: `LogClipboardContent` and `LogClipboardRule` (`QuickLogging/LogClipboard.swift`) hold the clipboard rules: a copied meal or copied/cut entries, which entries a paste uses (deleted ones skipped), clearing after a cut paste, the Log order, a selection's paste target and the Mac menu subjects. Tested on Linux (`LogClipboardTests`).
- HealthStore: `Meal.paste(_:)` replaces `Meal.paste(onto:)`; `Meal.moveIn(_:)` moves entries keeping `createdAt`, bumping `healthSyncVersion` and deleting emptied source meals, through `FoodEntry.move(_:into:in:)`, which Siri's `move(to:)` now also uses; `Meal.paste(_:moving:intoNewMealAt:…)` stores an empty meal with its first pasted food.
- App: food context menus (single-row and selection) have Copy, Cut and Paste; every meal's menu (empty meals too) and a meal header's context menu have Paste; cut rows are dimmed (VoiceOver value "Cut"); the toolbar Paste Meal button is gone. Edit > Cut/Copy/Paste (⌘X/⌘C/⌘V) act on the Log selection with shortcuts only while enabled. Today and the Trends inspector observe their meals' entries.
- Docs: README "Quick logging" and CLAUDE.md's re-logging rule.

### Noteworthy Events

- Undo bug found and fixed: `ModelUndo` captured a deleted meal's cascade children from the store (before the edit), so undoing a move whose source meal was emptied re-created a copy of the moved entry (new identifier) and deleted the original with the target meal. Deleted records still live after the save are now dropped (`withPermanentIdentifiers(droppingSurvivorsIn:)`); a HealthStore test covers undo and redo, including no Health tombstones.
- The Mac VM synced a half-edited test file once, giving a false build failure; rebuilt.
- UI test fixes after VM runs: the Mac Log returns to today after a section switch (moved a check before it), and on iPhone a long press on a row reached by scrolling back up from Dinner opened no menu, so the food copy-and-paste steps now run before scrolling down to Dinner.
- Code review gate JSON line:
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. …","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. …"}` (the brief says this gate always skips here; full detail is the readiness-file permission refusal and no other harness on PATH).
- Independent review (fresh subagent on `git diff origin/main...HEAD`): fixed (1) the undo action name was set even when a paste of cut foods into their own meal changed nothing; (2) a row count after scrolling to Dinner that could flake on iPhone (now Mac-only); (3) added tombstone and redo assertions to the move-undo test. Not acted on: (6) undoing a move restores the lower `healthSyncVersion`, which HealthKit ignores (pre-existing for every undoable synced edit, not this plan's); (7) the Mac Paste title is "Paste into Lunch" rather than "Paste" (deliberate, see Necessary follow-ups); (8) a safe force-unwrap in `logOrder`.

### Necessary follow-ups

- Decision for the user: the Mac Edit items are titled "Cut Food"/"Copy 2 Foods"/"Copy Meal"/"Paste into Lunch" (placeholders "Cut Food", "Copy Food", "Paste into Meal" when disabled) rather than plain "Paste", so they don't share titles with the system's Cut, Copy and Paste just below them.
- Decision for the user: a meal header's own context menu (iPad regular width and the Mac) also has Paste, next to Edit Meal….
- Possible issue: undoing any synced edit restores a lower Health sync version, which HealthKit ignores (pre-existing).
