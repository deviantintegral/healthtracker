---
id: 1
group: "clipboard-rules"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - swift
  - unit-testing
complexity_score: 3
execution_profile: "standard-implementation"
---
# Log clipboard rules in HealthCore

## Objective
Add the Foundation-only rules for the Log clipboard to HealthCore's `QuickLogging`: what the clipboard holds (a meal, or entries; copied or cut), which entries a paste uses, whether it clears after a paste, a selection's paste target, and what the Mac Edit menu items act on.

## Skills Required
Swift value types and Swift Testing on Linux.

## Acceptance Criteria
- [ ] A generic `LogClipboardContent<ID>` holds `.meal(ID)` or `.entries([ID])` and a mode (copied or cut). Cut only takes entries.
- [ ] `entriesToPaste` returns a meal's entries in order, or the copied entries in order, skipping missing ones; empty means Paste is disabled.
- [ ] `clearsAfterPaste` is true only for cut content; `isCut(_:)` says whether an entry shows dimmed.
- [ ] `LogClipboardRule.logOrder` orders entries as the Log shows them (meal type order, meal time, logged time); `pasteTarget` gives the single meal a selection is in, or `nil`.
- [ ] Copy and cut subjects for the Mac menu titles: foods (with a count) when entries are selected, else the meal for Copy.
- [ ] `cd Packages/HealthCore && swift test` passes with tests for each rule above.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/QuickLogging/`, tests in `Packages/HealthCore/Tests/HealthCoreTests/`. Foundation only.

## Input Dependencies
None.

## Output Artifacts
The clipboard value type and rules, used by the app's Log clipboard and menus.

## Implementation Notes
<details>
Follow the generic style of `MealSlot` and `LogAgainRule`. Write a few meaningful tests ("write a few tests, mostly integration"): cover a copied meal, copied entries in Log order, a cut set, missing entries skipped, empty result, a selection spanning meals, and clearing after a cut paste. Don't test trivial getters or framework behaviour.
</details>
