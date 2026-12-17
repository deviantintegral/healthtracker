---
id: 3
group: "log-banner"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - undo-manager
complexity_score: 5
execution_profile: "demanding"
---
# General banner with an undo guard, and Undo after deleting a logged food

## Objective
Turn `LogAgainBanner` into a shared banner (message, system image, one action button, dismiss) that keeps Log Again's look, identifiers and never-timing-out rule, add an undo guard for Undo banners, and show "Deleted Banana" / "Deleted 2 Foods" with Undo after deleting logged foods in the Log on iOS and iPadOS. Plan 70, findings A9 and the banner design.

## Skills Required
SwiftUI views; `UndoManager` notifications.

## Acceptance Criteria
- [ ] One banner view in the app (moved out of `LogView.swift` to a shared file, e.g. `HealthTracker/Log/ActionBanner.swift`) is used by Log Again with unchanged identifiers (`log-again-confirmation`, `log-again-show-today`, `log-again-dismiss`) and text.
- [ ] The banner stacks its message and buttons with `ViewThatFits` when they don't fit on one line.
- [ ] An Undo banner takes an `UndoManager` and hides itself when that manager closes another undo group, undoes or redoes after the banner appeared; its Undo calls `undo()` once and hides.
- [ ] `LogView.delete(_:)` sets the action name "Delete Food" and, on iOS only, shows "Deleted <name>" or "Deleted N Foods" (string-catalogue plural) with Undo (`log-deleted`, `log-deleted-undo`, `log-deleted-dismiss`), replacing a Log Again banner; changing day hides it. Each posts a VoiceOver announcement as Log Again does.
- [ ] `scripts/mac-vm/run.sh build` reports no warnings on macOS and iOS.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Text follows `docs/ui-text.md` ("Deleted", food names as logged).
- No timeout: the banner stays until acted on, dismissed, replaced, the day changes, or the undo guard hides it.
- Don't pass `Binding(get:set:)` into focused values (issues #194, #244).

## Input Dependencies
None.

## Output Artifacts
The shared banner and undo guard, used by task 4 inside Add Food. The delete banner in the Log.

## Implementation Notes
<details>
Current banner: `HealthTracker/Log/LogView.swift`, `LogAgainConfirmation` and `LogAgainBanner` near the end, shown in `LogView.body`'s `.overlay(alignment: .bottom)` from `@State confirmation`. Generalise the state to an enum or struct the overlay switches on (Log Again or Deleted), so one slot shows the newest. Every delete path (swipe `.onDelete`, entry context menu Delete, multi-selection Delete, Mac `onDeleteCommand`) goes through `LogActions.delete` → `LogView.delete(_:)`; only show the banner under `#if os(iOS)`.

Undo guard: observe `NSUndoManagerDidCloseUndoGroup`, `NSUndoManagerDidUndoChange` and `NSUndoManagerDidRedoChange` for the specific manager object, starting after the banner's own change has closed its group (subscribe after the edit returns). Any of them hides the banner. The banner's own Undo triggers `DidUndoChange`, which also hides it: fine.

Plan 69 (Today shows the full log through a shared meal-list component) may have landed: if `DayMealsList`/delete moved into a shared component, wire the banner where that component's delete action lands so Today gets it too.
</details>
