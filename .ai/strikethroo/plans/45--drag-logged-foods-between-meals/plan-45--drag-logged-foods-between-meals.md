---
id: 45
summary: "Drag a logged food from one meal and drop it on another to move it there, on iPhone, iPad and the Mac"
created: 2026-12-06
---

# Plan: Drag Logged Foods Between Meals

## Original Work Order

> **#192: Allow dragging logged food items between meals**
>
> (No body and no comments.)

## Plan Clarifications

The plan was written and refined in autonomous mode while the user was away. Every row says where its answer came from.

| Question | Answer |
| --- | --- |
| Does a drop move or copy the food? | Assumption, from "dragging … between meals": it moves it. The same entry changes meal, keeping its snapshot and Health sample identifiers; its `healthSyncVersion` is bumped (Health stores the meal time on the samples), and a source meal left empty is deleted, exactly as `FoodEntry.move` does for Siri. Copying with a modifier key is out of scope (not asked for; plan 44's Copy and Paste covers copying). |
| Which meals accept a drop? | Assumption: any other meal shown in the Log, saved or empty (the Log's UI-only meals), in any open window. Dropping on an empty meal stores the `Meal` together with the moved entry (the `EntryForm` rule in CLAUDE.md), with the empty meal's time and type. Dropping on the food's own meal does nothing. |
| Can foods be dragged to another day? | Assumption: only by dropping into another window that shows that day (Mac and iPad multitasking). Dropping on the day navigation to switch days is out of scope. |
| Where in the target meal does the food go? | Auto-resolved from `Meal.sortedEntries` (sorted by `createdAt`): the meal's order is by `createdAt`, and there is no manual reordering. The moved entry gets a new `createdAt`, so it comes last, wherever on the meal it was dropped. Reordering within a meal is out of scope. |
| How many foods does one drag carry? | Assumption: one, the dragged row. Multi-item drags of a List selection need UIKit drag sessions on iPad; moving several foods is plan 44's Cut and Paste. |
| What does the drag carry, and can it leave the app? | Assumption: an in-app `Transferable` payload holding the entry's `PersistentIdentifier`, under a new exported type `ca.furrypaws.healthtracker.log-entry` declared in `HealthTracker/Info.plist` next to the existing exported types. Other apps don't accept it, and drops from other apps aren't accepted. No plain-text representation (not asked for). |
| How does the user see where it will land? | Assumption, following platform convention: the target meal's section is highlighted while a drag is over it (`isTargeted`). |
| Is a move undoable? | Auto-resolved from CLAUDE.md: yes, through `ModelContext.edit(undoManager:_:)`, as one change named "Move". |
| What is the menu-command and accessibility path? | Auto-resolved from CLAUDE.md's Mac-assed rule and plan 44: moving foods already has menu commands through plan 44's Cut and Paste (⌘X, ⌘V), which also serve VoiceOver and keyboard users. This plan adds no menu item. Plan 44 should land first; if it doesn't, see Notes. |
| Is backwards compatibility needed? | Auto-resolved: no stored data or format changes. |
| Does dragging conflict with the iPhone context menu? (refinement) | Auto-resolved from platform behaviour: on iOS a long-press shows the context menu, and moving the finger lifts the row into a drag, as in Files and Reminders. Both stay on the same row; a UI test checks the context menu still opens. |

## Executive Summary

Moving a logged food to another meal today means deleting it and logging it again. This plan lets the user drag a food's row in the Log and drop it on another meal, saved or empty, on iPhone, iPad and the Mac. The food moves: it keeps its amount, label snapshot and Apple Health samples (with the sync version bumped so Health gets the new meal time), and lands last in the target meal. A source meal left empty is deleted, as Siri's move already does. Undo reverses it.

The write goes through the same HealthStore move helper as plan 44's Cut and Paste, so moving has one code path. The drag payload is an in-app type holding only the entry's identifier. The only rule (which drops are allowed) is a small HealthCore function tested on Linux; the drag and drop is SwiftUI, verified in CI.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| A food can't be moved between meals in the Log; only Siri can move one. | Drag a food's row onto another meal to move it. | #192. |
| Siri's `FoodEntry.move(to:)` is the only move path. | A shared HealthStore move helper serves Siri, plan 44's Paste and this drop. | One place for Health sync bumps and emptied-meal cleanup. |

### Background

- `LogView`'s rows (`MealSection.entryRow`) are plain buttons with a context menu on iPhone and compact iPad, and selectable rows in `selectableList` where the inspector is available.
- `FoodEntry.move(to:timestamp:timeZone:in:)` in HealthStore's `SpokenLogging.swift` bumps `healthSyncVersion` and deletes an emptied source meal.
- Plan 44 (#193, #114) adds a move helper into a given `Meal` that also renews `createdAt`; this plan uses it.

## Architectural Approach

```mermaid
flowchart LR
    R[Entry row .draggable] -->|LogEntryDrag: entry ID| S[Meal section .dropDestination]
    S --> Q{LogDropRule: other meal?}
    Q -- no --> X[ignore]
    Q -- yes --> E[ModelContext.edit: move helper]
    E --> M[entry.meal = target, createdAt renewed, healthSyncVersion + 1, empty source deleted]
```

### Drop Rule (HealthCore)

**Objective**: keep the one decision testable on Linux.

A function in `QuickLogging`, generic over identifiers like `MealSlot`, that says whether an entry from one meal may be dropped on a target (a saved meal other than its own, or an empty meal). Tested on Linux.

### Move Helper (HealthStore)

**Objective**: one write path for moving entries.

Use plan 44's helper that moves entries into a given `Meal` (sync version bump, `createdAt` renewed, emptied source deleted), plus its "insert the empty meal's `Meal` and move into it" variant. If plan 44 hasn't landed, this plan adds that helper as plan 44 describes, and plan 44 reuses it.

### Drag and Drop (App)

**Objective**: the interaction the issue asks for.

- A `Transferable` `LogEntryDrag` holding the entry's `PersistentIdentifier` (`CodableRepresentation` with the new exported type), resolved with `FoodEntry.withID` on drop; a deleted entry is ignored.
- `.draggable` on each entry row, in both the button rows and the selectable rows.
- `.dropDestination(for: LogEntryDrag.self)` on each meal section and empty meal, with the section highlighted while targeted; the drop calls the move inside `ModelContext.edit` with the action name "Move".
- Declare `ca.furrypaws.healthtracker.log-entry` (conforming to `public.data`) in `HealthTracker/Info.plist`'s `UTExportedTypeDeclarations`.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Drop targets on List sections are unreliable**: SwiftUI's `dropDestination` on a `Section` may not cover the header row or gaps.
    - **Mitigation**: attach the destination to the header and to each row of the section, all calling the same handler; the UI test drops on both a row and a header.
- **Dragging conflicts with selection or the context menu**: on the Mac a drag of an unselected row may first select it; on iOS long-press opens the context menu.
    - **Mitigation**: UI tests check selection, the context menu and a drag on each platform.
</details>

<details>
<summary>Implementation Risks</summary>

- **Order with plan 44**: both need the move helper.
    - **Mitigation**: plan 44 first; otherwise this plan adds the helper as plan 44 specifies (Notes).
</details>

## Success Criteria

### Primary Success Criteria

1. Dragging a food's row onto another meal on the same day moves it there, last in that meal, on iPhone, iPad and macOS; the target is highlighted during the drag.
2. Dropping on an empty meal stores that meal with the food; dropping on the food's own meal changes nothing.
3. The moved entry keeps its identifiers and snapshot, its `healthSyncVersion` is one higher, and a source meal left empty is deleted.
4. Edit > Undo ("Undo Move") restores the food to its original meal, including a deleted source meal.
5. The context menu and selection still work on the rows.
6. `swift test` passes in `Packages/HealthCore`; HealthStore and UI tests pass in CI.
7. A numbered-screenshot recording of a drag from lunch to dinner on iPhone and macOS (light mode), and a screenshot of a highlighted drop target in light and dark mode, are in the PR and meet Demo Readiness.

## Self Validation

1. Run `swift test` in `Packages/HealthCore`; confirm the drop rule tests (own meal refused, other saved meal and empty meal accepted).
2. Run the HealthStore tests (CI or `scripts/mac-vm/run.sh packages`): moving into a meal and into a new meal from an empty meal, with the sync version, `createdAt` order, emptied-source deletion and Undo asserted.
3. Run `scripts/mac-vm/run.sh build`, then the new Log drag UI tests with `-only-testing:` on macOS and iOS, seeded with a day of breakfast, lunch and dinner with named foods: drag a lunch food onto dinner's header and onto a dinner row, onto an empty snack meal, and onto its own meal; Undo; then long-press for the context menu.
4. Capture the screenshots and numbered drag sequence as XCUITest attachments (evidence tests named `testEvidence…`, colour scheme switched with `setAppearance(_:in:)`).
5. Check against Demo Readiness: the highlight is visible in dark mode; VoiceOver users still have Cut and Paste.

## Documentation

- README.md, "Quick logging": a bullet saying a logged food can be dragged onto another meal (saved or empty) to move it, with Undo, and that Cut and Paste does the same from the keyboard.
- CLAUDE.md: name the move helper as the only way to move entries between meals (Siri, Paste and drag).

## Resource Requirements

### Development Skills

SwiftUI drag and drop (`Transferable`, `draggable`, `dropDestination`), Uniform Type Identifiers, SwiftData with the project's undo pattern, XCUITest drag gestures on iOS and macOS.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or a Mac VM), Swift on Linux for HealthCore. No new dependencies.

## Notes

### Ordering With Other Plans

- **Lands after plan 44** (recommended): it supplies the move helper and the menu-command path (Cut and Paste) for this feature. If this plan lands first, it adds the helper and plan 44 reuses it; the Mac-assed menu rule is then met only once plan 44 lands, which the PR must say.

### Out of Scope

Copying by drag (Option-drag), dragging several foods at once, reordering within a meal, dropping onto the day navigation to change days, dragging meals, and drags to or from other apps.

## Change Log

- 2026-12-06: Created in autonomous mode from #192. No Open rows.
- 2026-12-06: Refined (autonomous baseline review). Drop targets cover a meal's header and rows (sections alone may miss drops); added the context-menu conflict on iOS with a UI check; made plan 44's helper the shared path, with a fallback if this plan lands first.
