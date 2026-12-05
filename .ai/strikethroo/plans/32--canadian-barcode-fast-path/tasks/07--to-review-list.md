---
id: 7
group: "app"
dependencies: [3, 6]
status: "completed"
created: 2026-12-05
skills:
  - swiftui
  - swiftdata
complexity_score: 6
---
# To Review list and correction view

## Objective
Show a To Review entry with a count in Foods. A draft opens the prefilled ScanReviewSheet with the barcode attached; a correction shows current against scanned values with Apply (through Food.replaceLabel, confirmed) and Dismiss; failed and other-device scans can be rescanned. Mac menu commands with shortcuts, undo and multiple windows.

## Skills Required
swiftui, swiftdata

## Acceptance Criteria
- [ ] Empty, draft, correction, failed and 'Scanning on another device' states render.
- [ ] Apply and Dismiss are each one undoable edit.
- [ ] Builds on the Mac VM for macOS and iOS.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
HealthTracker/Scanning and Foods.

## Input Dependencies
Tasks 3 and 6.

## Output Artifacts
The To Review list and the correction view.

## Implementation Notes
<details>

Complexity 6: several states across two platforms. Use HealthCore's LabelCorrection for the differences.

Test philosophy (copied from task generation): write a few tests, mostly integration. Test custom business logic, critical workflows, data transformations, edge cases in core functionality and integration points. Don't test framework behaviour, trivial getters/setters, static configuration or simple CRUD.
</details>
