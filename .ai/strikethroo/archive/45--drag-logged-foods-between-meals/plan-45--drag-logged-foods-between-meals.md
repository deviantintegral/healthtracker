---
id: 45
summary: "Drag logged foods from one meal and drop them on another to move them there (Option-drag copies), on iPhone, iPad and the Mac"
created: 2026-12-06
---

# Plan: Drag Logged Foods Between Meals

## Original Work Order

> **#192: Allow dragging logged food items between meals**
>
> (No body and no comments.)

## Plan Clarifications

The plan was first written in autonomous mode. The user answered its questions on 2026-12-06 (rows marked **User (2026-12-06)**), and plan 44's decisions were aligned the same day. Every other row says where its answer came from.

| Question | Answer |
| --- | --- |
| Does a drop move or copy the food? | **User (2026-12-06): a plain drag moves; Option-drag copies** (Mac, and iPad with a hardware keyboard). A move keeps the same entries, with their snapshot, logged time (`createdAt`) and Health sample identifiers; their `healthSyncVersion` is bumped (Health stores the meal time on the samples), and a source meal left empty is deleted, as `FoodEntry.move` does for Siri. A copy is a new entry re-logged through `FoodEntry.relog` (the food's current label, else the old snapshot), exactly like plan 44's Paste of copied foods, with new Health sync identifiers. |
| Which meals accept a drop? | Assumption: any meal shown in the Log, saved or empty (the Log's UI-only meals), in any open window. Dropping on an empty meal stores the `Meal` together with the dropped entries (the `EntryForm` rule in CLAUDE.md), with the empty meal's time and type. A *move* onto the foods' own meal does nothing; a *copy* onto it adds copies to that meal (as Option-drag duplicates in Finder). |
| What if the empty meal's type was saved meanwhile? | Auto-resolved from `EntryForm.savedMeal(standingInFor:)`: for a day's empty meal standing in for a missing type (`EmptyMeal.ID.slot`), a meal of that type saved since (another window, iCloud) is reused through HealthCore's `EmptyMeals.savedMeal`, so the day doesn't get a second one. A meal added with + is always its own. Once stored, an added empty meal is dropped from `LogView.addedMeals`, and a selection on it follows the stored meal, as Add Food does today. |
| Can foods be dragged to another day? | **User (2026-12-06): same day only**, plus dropping into another window that shows another day (Mac and iPad multitasking). No hover-to-switch-day on the day navigation; Cut and Paste (plan 44) moves foods to another day. |
| Where in the target meal do the foods go? | Auto-resolved from plan 44 (User, 2026-12-06) and `Meal.sortedEntries` (sorted by `createdAt`): **moved** foods keep their `createdAt`, so they sort among the target meal's foods by when they were first logged, and may land before them. **Copied** foods get a new `createdAt` from `FoodEntry.relog`, so they come after the meal's existing foods, in their original order. No schema change; reordering within a meal is out of scope. |
| How many foods does one drag carry? | **User (2026-12-06): the whole selection.** Where rows are selectable (iPad in regular width and the Mac, `selectableList`), dragging a selected row drags every selected food; dragging an unselected row drags only that row (Finder's convention). On iPhone and compact iPad, rows aren't selectable, so a drag carries one food. Selected meal headers aren't dragged (dragging meals is out of scope). Uses SwiftUI's native selection drag (see Architectural Approach). |
| What does the drag carry, and can it leave the app? | Assumption: an in-app `Transferable` payload holding entry `PersistentIdentifier`s, under a new exported type `ca.furrypaws.healthtracker.log-entry` declared in `HealthTracker/Info.plist` next to the existing exported type (`ca.furrypaws.healthtracker.backup`). Other apps don't accept it, and drops from other apps aren't accepted. No plain-text representation (not asked for). |
| How does the user see where it will land? | Assumption, following platform convention: the target meal is highlighted while a drag is over it (`isTargeted`), and the drag shows the system's copy badge (+) during an Option-drag. |
| Is a drop undoable? | Auto-resolved from CLAUDE.md: yes, through `ModelContext.edit(undoManager:_:)`, as one change named "Move" or "Paste" (copy), matching plan 44's names. |
| What is the menu-command and accessibility path? | Auto-resolved from CLAUDE.md's Mac-assed rule and plan 44: moving and copying foods already have menu commands through plan 44's Cut, Copy and Paste (⌘X, ⌘C, ⌘V), which also serve VoiceOver and keyboard users. This plan adds no menu item. Plan 44 should land first; if it doesn't, see Notes. |
| Which devices? | **User (2026-12-06): iPhone, iPad and the Mac.** |
| Is backwards compatibility needed? | Auto-resolved: no stored data or format changes (no schema change, as in plan 44). |
| Does dragging conflict with the iPhone context menu? | Auto-resolved from platform behaviour: on iOS a long-press shows the context menu, and moving the finger lifts the row into a drag, as in Files and Reminders. Both stay on the same row; a UI test checks the context menu still opens. |

## Executive Summary

Today a logged food can only be moved to another meal from Siri, or (with plan 44) by Cut and Paste. This plan lets the user drag a food's row in the Log, or several selected rows on the iPad and Mac, and drop them on another meal on the same day, saved or empty, on iPhone, iPad and the Mac. A plain drag moves the foods: they stay the same entries, keep their amount, label snapshot, logged time and Apple Health samples (with the sync version bumped so Health gets the new meal time), and sort among the target meal's foods by when they were logged. Holding Option copies instead: new entries re-logged through the usual snapshot rule, after the meal's existing foods. A source meal left empty by a move is deleted. Undo reverses either.

The writes go through plan 44's helpers (`Meal.moveIn` for moves, `Meal.paste(_:)` for copies), so Cut and Paste and drag and drop share one code path each. The drag payload is an in-app type holding only identifiers. The one rule (what a drop does: nothing, move or copy) is a small HealthCore function tested on Linux; the drag and drop is SwiftUI, verified in CI.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Foods can't be dragged in the Log. | Drag a food's row (or the selection) onto another meal to move it; Option-drag to copy. | #192; user answers. |
| Moving is Siri's `FoodEntry.move(to:)` (and plan 44's Cut and Paste). | Drops use plan 44's `Meal.moveIn` and `Meal.paste(_:)`. | One place for Health sync bumps, the snapshot rule and emptied-meal cleanup. |

### Background

- `LogView`'s rows (`MealSection.entryRow`) are plain buttons with a single-row context menu on iPhone and compact iPad, and tagged selectable rows in `selectableList` (iPad in regular width and the Mac), whose context menu is `contextMenu(forSelectionType:)`. Where rows are selectable, a meal's header is its section's first row.
- `EmptyMealSection` shows a header and an Add Food row; Add Food stores the meal with its first entry through `EntryForm`, reusing a meal saved meanwhile (`savedMeal(standingInFor:)`, built on HealthCore's `EmptyMeals.savedMeal`).
- `FoodEntry.move(to:timestamp:timeZone:in:)` in HealthStore's `SpokenLogging.swift` bumps `healthSyncVersion`, skips a move into the same meal and deletes an emptied source meal. `FoodEntry.withID` and `Meal.withID` resolve identifiers.
- Plan 44 (#193, #114; decided 2026-12-06) adds `Meal.moveIn(_:)` (moves entries into a meal, sharing `FoodEntry.move`'s body, `createdAt` kept), `Meal.paste(_:)` (re-logs source entries into a meal through `FoodEntry.relog`), and a helper that inserts an empty meal's `Meal` and pastes or moves into it in the same edit.
- Plan 44 records a risk that Today and Trends may not refresh after a moved food arrives on their day, since their refresh queries filter by `createdAt`. A drag into another window showing another day has the same risk; plan 44's fix (entry identifiers in the refresh tokens) covers it.

## Architectural Approach

```mermaid
flowchart LR
    R[Entry row, or selection: draggable] -->|LogEntryDrag: entry IDs| S[Meal header, rows, empty meal: dropDestination]
    S --> Q{LogDropRule: own meal? Option held?}
    Q -- nothing --> X[ignore]
    Q -- move --> M[edit 'Move': Meal.moveIn — same entries, createdAt kept, healthSyncVersion + 1, empty source deleted]
    Q -- copy --> C[edit 'Paste': Meal.paste — FoodEntry.relog, new entries last]
    S -. empty meal .-> E[reuse meal saved meanwhile via EmptyMeals.savedMeal, else insert Meal in same edit]
```

### Drop Rule (HealthCore)

**Objective**: keep the one decision testable on Linux.

A function in `QuickLogging`, generic over identifiers like `MealSlot`, that takes the dragged entries' meals, the target (a saved meal or an empty meal) and whether copying was asked for, and returns nothing, move or copy, with the entries it applies to: a move skips entries already in the target and is nothing if all are; a copy applies to every entry, its own meal included. Tested on Linux.

### Store Helpers (HealthStore)

**Objective**: one write path each for moving and copying.

Use plan 44's `Meal.moveIn(_:)` and `Meal.paste(_:)`, and its "insert the empty meal's `Meal` and move or paste into it" variant. If plan 44 hasn't landed, this plan adds those helpers as plan 44 describes (`createdAt` kept on moves, no schema change), and plan 44 reuses them.

### Drag and Drop (App)

**Objective**: the interaction the issue and the user's answers ask for.

- A `Transferable` `LogEntryDrag` holding an entry's `PersistentIdentifier` (`CodableRepresentation` with the new exported type), resolved with `FoodEntry.withID` on drop; deleted entries are skipped, and a drop with none left does nothing.
- Single rows (iPhone, compact iPad): `.draggable` on the button row in `MealSection.entryRow`.
- Selectable rows (iPad regular width, Mac): SwiftUI's selection drag, added in iOS and macOS 26: `.draggable(containerItemID:)` on each entry row and `.dragContainer(for:selection:)` on `selectableList`, so dragging a selected row carries the whole selection's entries (meal headers excluded). The exact names and signatures must be checked against the iOS 27 SDK; if they differ, use whatever native SwiftUI selection drag the SDK offers, not UIKit or AppKit.
- `.dropDestination(for: LogEntryDrag.self)` on each saved meal's header and on each of its rows, and on each empty meal's header and Add Food row, all calling one handler; the target meal is highlighted while targeted.
- Move or copy: the drop asks for a copy when Option is held (on the Mac, and on iPad with a hardware keyboard), shown with the system's copy badge, using SwiftUI's drop operation API (`dropConfiguration` / `DropOperation`, from iOS and macOS 26; check against the iOS 27 SDK). On iPhone without a keyboard, drags always move.
- The handler runs the rule, then calls the helper inside `ModelContext.edit` with the action name "Move" or "Paste". On an empty meal it first reuses a meal of that type saved meanwhile (as `EntryForm.savedMeal(standingInFor:)` does through `EmptyMeals.savedMeal`), else stores the empty meal's `Meal` in the same edit; then it removes the empty meal from `LogView.addedMeals` and moves any selection on it to the stored meal, as Add Food does.
- Declare `ca.furrypaws.healthtracker.log-entry` (conforming to `public.data`) in `HealthTracker/Info.plist`'s `UTExportedTypeDeclarations`.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Drop targets in an iOS `List` are unreliable**: `dropDestination` on a `Section` may not cover the header or gaps, and inside an iOS `List` row-level drops can lose to the List's own drag handling (`onInsert`, `onMove`; the rows already have `.onDelete`).
    - **Mitigation**: attach the destination to the header and to every row of each meal (Add Food included), all calling one handler. The UI tests drop on a header, an entry row and an empty meal's Add Food row, on both iOS and macOS. If row drops still fail on iOS, fall back to `List`'s `onInsert(of:)` on each meal's `ForEach`, calling the same handler.
- **Selection drag and modifier APIs are new**: `dragContainer`, `draggable(containerItemID:)` and the drop-operation API arrived in iOS and macOS 26 and may have changed.
    - **Mitigation**: check them against the iOS 27 SDK first (`scripts/mac-vm/run.sh build`); keep to native SwiftUI.
- **Dragging conflicts with selection or the context menu**: on the Mac a drag of an unselected row may first select it; on iOS a long-press opens the context menu.
    - **Mitigation**: UI tests check selection, the context menu and a drag on each platform.
- **Today and Trends in another window don't refresh after a moved food arrives on their day** (moved foods keep an older `createdAt`).
    - **Mitigation**: plan 44's refresh-token fix; if plan 45 lands first, it includes that fix.
</details>

<details>
<summary>Implementation Risks</summary>

- **Order with plan 44**: both need the move and paste helpers.
    - **Mitigation**: plan 44 first; otherwise this plan adds them as plan 44 specifies (Notes).
</details>

## Success Criteria

### Primary Success Criteria

1. Dragging a food's row onto another meal on the same day moves it there, on iPhone, iPad and macOS; the target is highlighted during the drag. The moved food sorts among the target's foods by its original logged time.
2. On iPad (regular width) and the Mac, dragging one of several selected foods moves all of them; dragging an unselected row moves only it.
3. Option-drag (Mac, and iPad with a keyboard) copies instead: new entries through `FoodEntry.relog`, after the target's existing foods; the originals stay, and the drag shows the copy badge.
4. Dropping on an empty meal stores that meal with the foods (reusing a meal of that type saved meanwhile) and removes the empty row; a plain drop on the foods' own meal changes nothing.
5. Moved entries keep their identifiers, snapshot and `createdAt`, their `healthSyncVersion` is one higher, and a source meal left empty is deleted.
6. Edit > Undo ("Undo Move" or "Undo Paste") restores the previous state, including a deleted source meal.
7. The context menu and selection still work on the rows.
8. `swift test` passes in `Packages/HealthCore`; HealthStore and UI tests pass in CI.
9. Screenshots of a highlighted drop target on iPhone, iPad and macOS, in light and dark mode, and of the copy badge during an Option-drag on macOS, are in the PR. Recordings from numbered screenshots show: a drag from lunch to dinner on iPhone and macOS; a multi-food selection drag on macOS; an Option-drag copy on macOS. All meet Demo Readiness.

## Self Validation

1. Run `swift test` in `Packages/HealthCore`; confirm the drop rule tests: a move onto the own meal gives nothing; a move onto another saved meal or an empty meal gives move; a mixed selection skips entries already in the target; a copy onto any meal, its own included, gives copy for every entry.
2. Run the HealthStore tests (CI or `scripts/mac-vm/run.sh packages`): moving into a meal and into a new meal from an empty meal (identifiers and `createdAt` kept, sync version + 1, emptied source deleted); copying into a meal (new entries last, snapshot rule); reusing a meal saved meanwhile for an empty-meal slot; Undo of each.
3. Run `scripts/mac-vm/run.sh build` (confirming the drag APIs against the iOS 27 SDK), then the new Log drag UI tests with `-only-testing:` on macOS and iOS (and the iPad job, which CI runs for the changed class), seeded with a day of breakfast, lunch and dinner with named foods and an empty snack: drag a lunch food onto dinner's header, onto a dinner row, onto the empty snack's Add Food row, and onto its own meal; on macOS, select two lunch foods and drag them to dinner, then Option-drag one to breakfast; Undo each; then long-press for the context menu on iOS.
4. Capture the screenshots and numbered drag sequences as XCUITest attachments (evidence tests named `testEvidence…`, launched once per seed, colour scheme switched with `setAppearance(_:in:)`).
5. Check against Demo Readiness: the highlight is visible in dark mode; long food names in the drag preview; VoiceOver users still have Cut, Copy and Paste.

## Documentation

This plan updates documentation and CLAUDE.md (POST_PLAN question):

- README.md, "Quick logging": a bullet saying logged foods can be dragged onto another meal on the same day (saved or empty) to move them, or Option-dragged to copy them, several at once where foods can be selected, with Undo; and that Cut, Copy and Paste do the same from menus and the keyboard.
- CLAUDE.md: name drag and drop alongside Siri and Paste in the rule naming `Meal.moveIn` and `Meal.paste(_:)` as the only ways to move or paste entries into a meal.

## Resource Requirements

### Development Skills

SwiftUI drag and drop (`Transferable`, `draggable`, `dragContainer`, `dropDestination`, drop operations), Uniform Type Identifiers, SwiftData with the project's undo pattern, XCUITest drag gestures (with a modifier key on macOS) on iOS and macOS.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or a Mac VM), Swift on Linux for HealthCore. No new dependencies.

## Notes

### Ordering With Other Plans

- **Lands after plan 44** (recommended): it supplies `Meal.moveIn`, `Meal.paste(_:)`, the empty-meal variant, the Today/Trends refresh fix and the menu-command path (Cut, Copy and Paste). If this plan lands first, it adds those helpers and the refresh fix as plan 44 specifies (moves keep `createdAt`, no schema change), and plan 44 reuses them; the Mac-assed menu rule is then met only once plan 44 lands, which the PR must say.

### Out of Scope

Dragging between days other than into another window (no hover-to-switch-day; user, 2026-12-06), reordering within a meal, dragging meals, and drags to or from other apps.

## Change Log

- 2026-12-06: Created in autonomous mode from #192. No Open rows.
- 2026-12-06: Refined (autonomous baseline review). Drop targets cover a meal's header and rows (sections alone may miss drops); added the context-menu conflict on iOS with a UI check; made plan 44's helper the shared path, with a fallback if this plan lands first.
- 2026-12-06: Refined with the user's answers (interactive). Dragging a selected row drags the whole selection (native SwiftUI selection drag, to check against the iOS 27 SDK); same day only, plus other windows; Option-drag copies through `FoodEntry.relog` (copies land last) and copying left Out of Scope; iPhone, iPad and Mac. Aligned with plan 44's decisions: moved foods keep `createdAt` and sort by it (no renewal, no schema change), using `Meal.moveIn` and `Meal.paste(_:)`. Added reuse of a meal saved meanwhile for an empty-meal drop and clearing `addedMeals`, the iOS `List` drop-target risk with header, row and Add Food drop tests, and the Today/Trends refresh risk; corrected the multi-item drag claim and the exported-type wording. Refreshed the summary, architecture, diagram, risks, success criteria, self validation and documentation.

## Task Dependencies

```mermaid
graph TD
    001[Task 1: HealthCore drop rule] --> 004[Task 4: Drop destinations and handler]
    003[Task 3: Drag payload and sources] --> 004
    004 --> 005[Task 5: Drag UI tests]
    004 --> 006[Task 6: README and CLAUDE.md]
    002[Task 2: HealthStore drop write tests]
```

## Execution Blueprint

**Validation Gates:**
- Reference: `.ai/strikethroo/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Rule, store coverage and drag sources
**Parallel Tasks:**
- ✔️ Task 1: HealthCore drop rule for dragged foods
- ✔️ Task 2: HealthStore tests for the drop write paths, with undo
- ✔️ Task 3: Drag payload and draggable food rows

### ✅ Phase 2: Dropping
**Parallel Tasks:**
- ✔️ Task 4: Drop destinations, move or copy, and the shared handler (depends on: 1, 3)

### ✅ Phase 3: Tests and documentation
**Parallel Tasks:**
- ✔️ Task 5: UI tests: drag gate tests and evidence screenshots (depends on: 4)
- ✔️ Task 6: README and CLAUDE.md for drag and drop (depends on: 4)

### Execution Summary
- Total Phases: 3
- Total Tasks: 6

## Execution Summary

**Status**: ✅ Completed Successfully (Mac only: iOS drag and drop deferred, see below)
**Completed Date**: 2026-12-10

### Results
- HealthCore `LogDropRule` decides a drop (nothing, move or copy), tested on Linux (`swift test`: 434 tests passed after merging `main`).
- HealthStore tests cover the drop write paths with undo (`packages` passed on the Mac VM).
- On the Mac, logged foods (or the selection) drag onto any meal's header, food rows or Add Food, saved or empty: a plain drop moves through `Meal.moveIn`, an Option-drop copies through `Meal.paste`, in one undoable change; Paste and drops share `LogView.transfer`. The targeted meal is tinted.
- `LogDragTests` (macOS) and README/CLAUDE.md updated. Bug #256 (Delete Meal's undo on macOS) fixed on the same branch: the confirmation moved from the List row to `LogView`.

### Noteworthy Events
- **iOS dropped from scope.** On iOS 27 no drop target inside the Log's `List` receives a drop (per-row and header `dropDestination`, `ForEach` insertion drops, `onInsert`), while the same synthesized drag from a List row drops on plain views outside the List. Time-boxed to an hour (probe branch `probe/ios-drop`); the iOS Log offers no drag rather than one that can't drop. #192 stays open for iOS.
- **XCUITest limits.** A synthesized Option-drag moves rather than copies (also with an `onModifierKeysChanged` fallback, which was reverted), so `testMacOptionDragCopiesAFood` skips; Option-copy and its badge are unverified. XCUITest reads Edit > Undo as plain "Undo" for every action, even AppKit typing, while the undo manager reports "Undo Paste" (checked in-app on the VM), so tests assert Undo is enabled and works, not its title.
- **Mac VM state.** `screencapture` from the evidence test raised a Screen Recording warning (`universalAccessAuthWarn`) that stayed up and made later tests "not hittable"; the helper was removed and the dialog killed on the VM it ran on.
- **Code review gate.** The certified review did not run. Gate output, verbatim:
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ... codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped."}`
  (the readiness-check stderr, an approval prompt in the reviewer session, is elided as `...`). An uncertified independent review by a fresh agent followed. Acted on: the UI test selection fixture lacked `LogDragTests` (fixed). Not acted on: the Option-copy test can't fail (an XCUITest limit; recorded as unverified); Paste into a selected empty meal now keeps the selection on the stored meal (intended: the plan asks drops to follow the stored meal as Add Food does, and Paste shares the path).

### Necessary follow-ups
- iOS drag and drop in the Log (#192): needs a non-`List` drop surface or a fix for drops inside `List` on iOS 27; check by hand on a device first.
- Check Option-drag copy, its copy badge, the drop highlight in light and dark, and the Edit menu's "Undo Move" / "Undo Paste" / "Undo Delete Meal" titles by hand on a real Mac.
