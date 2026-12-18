---
id: 3
group: "iphone-undo"
dependencies: [1, 2]
status: "completed"
created: 2026-12-16
skills:
  - swift
  - watchconnectivity
complexity_score: 4
execution_profile: "standard-implementation"
---
# WatchLink: record logged entries and apply undo requests

## Objective
Wire the ledger and `apply` together in the iPhone app's `WatchLink`, so food logs record their entries and undo requests are answered.

## Skills Required
Swift and WatchConnectivity (iOS-only app code).

## Acceptance Criteria
- [ ] After a food request saves (the existing second save succeeds), the ledger records its entries' `syncID`s with its outcome.
- [ ] An `undoFood` request is deduped by its own ID as today; the ledger lookup decides: unknown → the new failure; nothing to delete → success without an edit; entries → `apply` inside `context.edit(undoManager: nil)`, then the existing save check and outcome recording.
- [ ] The reply and the snapshot (with `requestOutcomes`) go back exactly as for other requests.
- [ ] `scripts/mac-vm/run.sh build` passes with no warnings (or exits 75; then CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Watch/WatchLink.swift` (`apply(requestData:)`, ledger load/save).

## Input Dependencies
Tasks 1 and 2.

## Output Artifacts
The iPhone answering undo requests.

## Implementation Notes
<details>
- In the `switch request.payload` that decodes identifiers, add `case .undoFood: break` and look up the ledger before the edit.
- Record entries only when the final failure is `nil` (after the second save), so a rolled-back log isn't undoable.
- App code can't be built on Linux; say so in the PR and rely on the Mac VM `build` and CI.
</details>
