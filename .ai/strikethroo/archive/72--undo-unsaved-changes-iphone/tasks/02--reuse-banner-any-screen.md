---
id: 2
group: "banner"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 4
execution_profile: "demanding"
---
# Reuse plan 70's banner and undo guard on any screen

## Objective
Make the shared banner and undo guard that plan 70 builds (for Log Again, one-tap logging and deleting logged foods) usable from Foods, Weight and My Goals, without a second implementation.

## Skills Required
SwiftUI (iOS and macOS), Foundation `UndoManager`.

## Acceptance Criteria
- [ ] Start from `main`: find plan 70's banner view (planned as `HealthTracker/Log/ActionBanner.swift`) and its undo guard. If plan 70 hasn't landed, build them to plan 70's task 3 specification (`.ai/strikethroo/plans/70--faster-add-food/tasks/03--general-banner-delete-undo.md`, or the archived copy) and say so in the PR.
- [ ] `git mv` the banner file (and the guard, if separate) to `HealthTracker/Shared/`; no behaviour change for its existing uses; plan 70's identifiers (`log-again-*`, `log-deleted-*`, Add Food's) unchanged.
- [ ] `HealthTracker/Shared/UndoBanner.swift`: an iOS-only modifier (no-op on macOS) a screen attaches with its offer state and `UndoManager`: shows the banner with "Undo" and Dismiss, uses plan 70's guard, hides on `onDisappear`, identifiers `undo-banner`, `undo-banner-undo`, `undo-banner-dismiss`. A helper offers a banner after an edit only when the edit registered an undo (`undoManager.canUndo` and `undoManager.undoActionName` equals the action name just set); skip if plan 70's code already guarantees this.
- [ ] `grep -rln "regularMaterial, in: .capsule" HealthTracker` lists only the shared banner file.
- [ ] Mac VM: `scripts/mac-vm/run.sh build` passes with no warnings (exit 75 = no VM: say so and rely on CI).

## Technical Requirements
- Undo must use the same manager the edit used through `ModelContext.edit(undoManager:_:)`; never set `ModelContext.undoManager`.
- No time-out (plan 70's and `LogAgainBanner`'s rule).

## Input Dependencies
Plan 70's banner and guard on `main` (or built here if absent).

## Output Artifacts
The shared banner in `HealthTracker/Shared/` and `.undoBanner`, used by tasks 3 and 4.

## Implementation Notes
<details>
- Moving the file changes CI test selection: `HealthTracker/Shared/` maps to `core`. Task 7 adds a file entry for it; until then a PR touching it runs the core set, which is fine.
- Plan 70's guard subscribes to `NSUndoManagerDidCloseUndoGroup`, `NSUndoManagerDidUndoChange` and `NSUndoManagerDidRedoChange` for the specific manager after the edit returns; reuse it rather than writing another.
- Read the plan's "Shared banner, reused from plan 70" section.
</details>
