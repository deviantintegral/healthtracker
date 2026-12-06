---
id: 44
summary: "Copy and cut logged foods from their context menu, and paste foods or a copied meal into any meal through that meal's menu, replacing the Log toolbar's Paste Meal button"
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

The plan was written in autonomous mode while the user was away. Rows marked **Open — needs user** wait on the user; every other row says where its answer came from.

| Question | Answer |
| --- | --- |
| What does Cut do to the cut entries? | **Open — needs user.** Recommended (A): Cut only marks the entries (the clipboard holds them as cut and the rows show dimmed), and Paste *moves* them into the target meal, keeping the same entries and bumping their Health sync version, as Siri's `FoodEntry.move` does. Nothing changes if the user never pastes. The alternative (B): Cut removes the entries at once (with Health tombstones through `HealthRecords.delete`) and the clipboard keeps a value copy that Paste re-creates as new entries. (A) needs no value clipboard, keeps each entry's snapshot and Health sample, and matches the existing helpers; (B) matches how Cut behaves in text on iPhone. Until answered, the plan assumes (A). |
| Is the clipboard the system pasteboard? | Auto-resolved from `MealClipboard` and README "Quick logging": no. It stays in the app, holding only identifiers, shared by its windows, so iOS never asks to allow pasting and foods can't be pasted into other apps. It now holds either a meal or a set of entries, and whether they were copied or cut. |
| Where does Copy and Cut appear for entries? | From #193: in a logged food's context menu (long-press on iPhone and iPad, right-click on the Mac), next to Log Again Today. With several entries selected (iPad and Mac), they act on all of them. Copy Meal stays in the meal's three-dot menu. Assumption, kept minimal: no Cut Meal (not asked for). |
| Where does Paste appear? | From #114: in every meal's three-dot menu ("Paste", disabled when the clipboard is empty), including an empty meal's menu (the Log's UI-only meals). The Log toolbar's Paste Meal button is removed. |
| What does Paste into a meal do? | From #114 ("copy a meal from lunch and paste it into dinner"): it adds the clipboard's foods to *that* meal, keeping the meal's own type, time and note. A copied meal pastes its entries; copied entries paste themselves. Copies are re-logged through `FoodEntry.relog` (current label, else the old snapshot), in their original order, after the meal's existing entries. Pasting into an empty meal stores the `Meal` together with its first entry (the `EntryForm` rule in CLAUDE.md), with the empty meal's time. |
| What happens to the clipboard after Paste? | Assumption, following Finder: copied foods stay on the clipboard and can be pasted again; cut foods are cleared after they are pasted once. |
| How do the Mac's Edit menu items change? | Assumption, following CLAUDE.md's "Mac-assed" rule and the existing `MealPasteboardCommands` (which explains why the items sit before the system's Cut, Copy and Paste): **Copy** (⌘C) and **Cut** (⌘X) act on the selected entries, or Copy on a selected meal header; **Paste** (⌘V) pastes into the selected meal (a meal header, or entries in one meal). Titles say what they act on ("Copy Meal", "Copy 2 Foods", "Cut Food", "Paste"). Each has its shortcut only while enabled, so text fields keep ⌘C, ⌘X and ⌘V, as today. |
| What does ⌘V do with nothing selected? | Assumption: Paste is disabled. The old "paste the meal onto the shown day" is now done by selecting (or opening the menu of) that day's meal of the type wanted. |
| Can foods be pasted into another day? | From #193 ("other meals or days"): yes. The clipboard is shared across days and windows; go to the other day and use Paste on one of its meals (an empty meal included). |
| Are the pasted entries a new undoable change? | Auto-resolved from CLAUDE.md ("make user edits through `ModelContext.edit(undoManager:_:)`"): yes. Paste is one undoable change ("Paste"); for cut foods it is "Move". Copy and Cut themselves change no data, so they aren't undoable. |
| Does this change Health sync? | Auto-resolved from CLAUDE.md's Health rules: copied foods become new entries with new sync identifiers (as Paste Meal does today). Under (A), moved entries keep their identifiers and their `healthSyncVersion` is bumped, because Health stores the meal time on the samples. A source meal left empty by a move is deleted, as `FoodEntry.move` does. |
| What happens if a copied or cut food was deleted before Paste? | Assumption: it is skipped. If nothing on the clipboard still exists, Paste is disabled. |
| Is backwards compatibility needed? | Auto-resolved: no stored data changes. No schema, backup or Health format change. |
| Where do moved (cut) entries go in the target meal's order? (refinement) | Auto-resolved from `Meal.sortedEntries` (sorted by `createdAt`): a moved entry keeps its `createdAt`, so it would land among the target's entries by its old time. Assumption: the paste-move helper gives moved entries new `createdAt` values a millisecond apart (as `relogEntries` does), so pasted foods always come after the meal's existing ones, in clipboard order. Siri's `move(to:)` keeps today's behaviour. |
| Who can act on several entries at once? (refinement) | Auto-resolved from `LogView`: multi-selection exists only where the inspector is available (iPad in regular width and the Mac, `selectableList`). On iPhone, Copy and Cut act on the long-pressed food. |
| What does Paste do with cut entries already in the target meal? (refinement) | Assumption: they are left where they are (`FoodEntry.move` already skips a move into the same meal); the rest move, and the clipboard clears. |
| Which existing UI tests change? (refinement) | Auto-resolved: `QuickLoggingTests.testRecentsLogAgainCopyPasteAndFavourites` and `testMacMenuCommandsAndShortcuts` use `meal-copy` and the toolbar's `log-paste-meal`; both are updated, so CI runs their evidence tests without the `ui-evidence` label. |

## Executive Summary

Today the Log can copy a whole meal (Copy Meal in its three-dot menu) and paste it as a new meal on the shown day from a toolbar button. A single food can't be copied, nothing can be cut, and a copied lunch can't be added to dinner.

This plan adds Copy and Cut to a logged food's context menu, and moves Paste from the toolbar into each meal's three-dot menu, where it adds the copied foods (or the copied meal's foods) to that meal on any day. On the Mac, Edit > Copy, Cut and Paste (⌘C, ⌘X, ⌘V) do the same for the selection. Copies go through the existing re-log rule; cut foods are moved (assuming the recommended answer to the open question), so they keep their Health samples.

The rules (what is on the clipboard, what Paste targets, which entries survive) are small HealthCore functions tested on Linux; the writes are HealthStore helpers next to `Meal.paste` and `FoodEntry.move`; the menus are SwiftUI, verified in CI.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Only a whole meal can be copied (Copy Meal). | A logged food, or several selected, can be copied or cut from the context menu. | #193. |
| Paste Meal is a Log toolbar button that adds a new meal at the copied meal's time. | Paste is in each meal's three-dot menu (empty meals too) and adds the foods to that meal. The toolbar button is gone. | #114: paste lunch into dinner. |
| The clipboard holds one meal. | It holds a meal or a set of entries, copied or cut. | Needed for #193. |
| Mac: Edit > Copy Meal (⌘C) and Paste Meal (⌘V). | Edit > Copy, Cut and Paste for the Log selection (⌘C, ⌘X, ⌘V). | Mac-assed rule: every feature has menu commands. |

### Background

- `MealClipboard` (`HealthTracker/Log/QuickLogCommands.swift`) is an in-memory, app-wide holder of a meal's `PersistentIdentifier`. `MealPasteboardCommands` explains at length why its items come before the system's pasteboard group and only have a shortcut while enabled; keep that structure.
- `Meal.paste(onto:)` and `relogEntries(into:)` (`Packages/HealthStore/Sources/HealthStore/QuickLogging.swift`) already re-log a meal's entries with `FoodEntry.relog`. `FoodEntry.move(to:)` (`SpokenLogging.swift`) moves an entry between meals, bumps its sync version and deletes an emptied source meal.
- `PasteRule.timestamp` (HealthCore) is used only by the toolbar paste and Siri's target; it stays for Siri.
- Issue #192 (drag logged foods between meals) needs the same move helper; see Notes.

## Architectural Approach

```mermaid
flowchart LR
    A[Entry context menu: Copy / Cut] --> C[(LogClipboard: meal or entries, copied or cut)]
    B[Meal menu: Copy Meal] --> C
    C --> D[Meal menu: Paste]
    E[Mac Edit menu ⌘C ⌘X ⌘V] --> C
    D --> F{copied or cut?}
    F -- copied --> G[FoodEntry.relog into meal]
    F -- cut --> H[FoodEntry.move into meal]
```

### Clipboard Rules (HealthCore)

**Objective**: keep the decisions testable on Linux.

A small value type in `QuickLogging` describes the clipboard's content generically over an identifier (a meal, or an ordered list of entries; copied or cut), as `MealSlot` and `LogAgainRule` already are. Functions decide: which entries a paste uses (a meal's entries in order, or the copied entries in their Log order, skipping missing ones); whether Paste is enabled; whether the clipboard clears after a paste (cut only); and the Mac menu titles' counts. No SwiftData.

### Store Helpers (HealthStore)

**Objective**: one place for each write, as CLAUDE.md requires.

- `Meal.pasteEntries(_:into:)`-style helper that re-logs a list of source entries into an existing meal, built on the existing private `relogEntries` path (generalised to take entries), so the snapshot rule stays in `FoodEntry.relog`.
- A move helper that moves entries into a given `Meal`, sharing `FoodEntry.move`'s body (sync version bump, emptied source meal deleted) and giving the moved entries new `createdAt` values so they follow the meal's existing entries (see Plan Clarifications). The Siri `move(to: SpokenLogTarget)` calls the shared body and keeps its current ordering.
- Pasting into an empty meal: a helper that inserts the `Meal` with the empty meal's time and type and then pastes or moves into it, in the same edit, so the meal is never stored empty.
- All called inside `ModelContext.edit(undoManager:_:)`, with action names "Paste" or "Move".

### Log UI (App)

**Objective**: the menus the issues ask for.

- Rename `MealClipboard` to a Log clipboard holding the HealthCore value; still identifiers only, still app-wide.
- Entry context menu (the single-row menu and the selection menu, iOS and Mac): Copy and Cut, after Log Again Today. Cut entries show dimmed until pasted or the clipboard changes.
- Meal three-dot menu (saved and empty meals): Paste, after Copy Meal, disabled when nothing pasteable is on the clipboard.
- Remove the toolbar's Paste Meal button (`log-paste-meal`) and update the two `QuickLoggingTests` that use it.
- Mac: `MealPasteboardCommands` gains Cut and retitles its items; the focused value carries copy, cut and paste closures for the window's selection.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **⌘X, ⌘C, ⌘V taken from text fields**: the comment in `MealPasteboardCommands` records how this broke before.
    - **Mitigation**: keep the same structure (items before `.pasteboard`, shortcut only while enabled, withheld while a sheet or inspector field is active) and extend the existing Mac UI test that types into a text field.
- **Moving entries breaks Health sync**: a moved entry's samples carry the old meal time.
    - **Mitigation**: reuse `FoodEntry.move`'s body, which bumps `healthSyncVersion`; a HealthStore test asserts the bump and the emptied-meal deletion.
</details>

<details>
<summary>Implementation Risks</summary>

- **The Open row changes Cut's design**: answer (B) needs a value clipboard and a re-log-from-snapshot path.
    - **Mitigation**: don't execute this plan until the row is answered (see the "plans with open questions" rule).
- **Overlap with #192 (drag between meals)**: both need moving entries into a meal.
    - **Mitigation**: the move helper here is the one #192's plan uses; whichever lands second reuses it.
</details>

## Success Criteria

### Primary Success Criteria

1. A logged food's context menu has Copy and Cut; with several entries selected they act on all of them.
2. Every meal's three-dot menu, empty meals included, has Paste; Paste adds the copied foods, or a copied meal's foods, to that meal on any day, after its existing entries, keeping the meal's type, time and note. The toolbar Paste Meal button is gone.
3. Pasting cut foods moves them (same entries, sync version bumped, emptied source meal deleted) and clears the clipboard; copied foods can be pasted repeatedly.
4. Each paste is one undoable change, and Undo restores the previous state exactly.
5. On the Mac, Edit > Copy, Cut and Paste (⌘C, ⌘X, ⌘V) work on the Log selection, and ⌘C, ⌘X and ⌘V still edit text in fields and sheets.
6. `swift test` passes in `Packages/HealthCore` with the new clipboard rule tests; HealthStore and UI tests pass in CI.
7. Screenshots of the entry context menu, the meal menu with Paste, an empty meal's menu with Paste, and the Mac Edit menu, on iPhone, iPad and macOS in light and dark mode, are in the PR and meet Demo Readiness; a numbered-screenshot recording shows copy lunch → paste into dinner, and cut a food → paste on another day.

## Self Validation

1. Run `swift test` in `Packages/HealthCore`; confirm the clipboard rule tests cover a copied meal, copied entries in Log order, a cut set, missing entries skipped, an empty result disabling Paste, and clearing after a cut paste.
2. Run the HealthStore tests (CI, or `scripts/mac-vm/run.sh packages`) and confirm tests for: pasting entries into an existing meal (snapshot rule, order after existing entries), pasting into a new meal from an empty meal (meal and entries in one edit), moving cut entries (same identifiers, `healthSyncVersion` + 1, emptied source meal deleted), and Undo of each.
3. Run `scripts/mac-vm/run.sh build`, then the changed UI tests with `-only-testing:` on macOS and iOS: copy a lunch meal and paste into dinner (dinner gains lunch's foods, lunch unchanged); cut one food and paste it into another day's breakfast (it leaves the source); copy one food, paste twice; Undo; on the Mac, ⌘C/⌘X/⌘V on the selection and in a text field.
4. Attach the screenshots listed in Success Criteria 7 as XCUITest attachments (evidence tests named `testEvidence…`, colour scheme switched with `setAppearance(_:in:)`), seeded with a realistic day (breakfast, lunch, dinner with named foods). Make the flow recording from numbered screenshots.
5. Check each screenshot against Demo Readiness: long food names in menus, dimmed cut rows readable in dark mode, VoiceOver labels on the new items.

## Documentation

- README.md, "Quick logging": replace the "Copy and paste a meal" bullet with Copy and Cut on foods, Copy Meal, and Paste in a meal's menu (adds to that meal, any day; cut foods move); update the Mac bullet's shortcuts (⌘C, ⌘X, ⌘V).
- CLAUDE.md: extend the re-logging rule to name the new paste and move helpers as the only way to paste or move entries into a meal, and say the clipboard rules live in HealthCore's `QuickLogging`.

## Resource Requirements

### Development Skills

SwiftUI menus, context menus and `Commands`; SwiftData and the project's `ModelContext.edit` undo pattern; XCUITest on iOS and macOS.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or a Mac VM), Swift on Linux for HealthCore. No new dependencies.

## Notes

### Ordering With Other Plans

- **#192 (drag logged foods between meals)**: shares the move helper. No required order.
- Plan 24 (UI text review): if it lands first, its rules apply to the new menu titles.

### Out of Scope

Cut Meal; pasting into other apps or from them; Paste in the entry context menu; drag and drop (#192).

## Change Log

- 2026-12-06: Created in autonomous mode from #193 and #114. One Open row (what Cut does).
- 2026-12-06: Refined (autonomous baseline review). Moved entries now follow the target meal's existing entries (new `createdAt`); stated that multi-selection is iPad and Mac only; cut entries already in the target stay put; named the two UI tests that change.
