---
id: 4
group: "scanning"
dependencies: []
status: "completed"
created: 2026-12-22
skills:
  - swiftui
  - xcuitest
complexity_score: 3
execution_profile: "standard-implementation"
---
# Check Label in One Step

## Objective
Apply a scanned label without a second question, and show the new serving's weight.

## Skills Required
swiftui, xcuitest

## Acceptance Criteria
- [x] Apply Scanned Label applies, closes the sheet and stays one undoable change; no dialog appears.
- [x] The description under Food shows only when the label agrees with the saved values.
- [x] New Serving Sizes shows "1 package (64 g)", or the volume, or the name alone when neither is known or the name already has it.
- [x] `BarcodeTests` passes on the iOS VM.

## Technical Requirements
`HealthTracker/Scanning/PendingScansSection.swift` (the correction sheet), `HealthTrackerUITests/BarcodeTests.swift`.

## Input Dependencies
None.

## Output Artifacts
None used by other tasks.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Remove `confirmingApply`, its `.confirmationDialog` and `.observes(confirmingApply)`; the button calls `apply()`.
- Look for an existing serving formatter (`grep -rn "struct ServingSize" -A25 Packages/HealthCore/Sources`, `PortionText`) before writing one. If a new rule is needed, put it in HealthCore with a Linux test.
- Keep the other footers. Update the doc comment that says Apply asks first.
- Write a few tests, mostly integration: custom rules and critical flows only. Extend an existing test rather than adding an app launch. Never relaunch only to change the colour scheme (`setAppearance(_:in:)`). Screenshot-only tests are named `testEvidence…`.
- Follow `CLAUDE.md` and `docs/ui-text.md`: curly apostrophes, Canadian English, no build warnings. A view whose control sets presentation state must read it (`.observes(…)`).
- Linux can't build app code. Check with `scripts/mac-vm/run.sh build` and the named UI test classes; exit 75 means no VM, so say it's untested.
- Never mention recordings, transcripts, or who gave the feedback, in code, commits or docs.
</details>
