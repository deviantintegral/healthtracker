---
id: 2
group: "file-import"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - swiftui-macos
  - xcuitest
complexity_score: 6
complexity_notes: "Investigation on the Mac VM before the fix; the cause is unknown until reproduced."
---
# Reproduce and fix the Mac file import bug (#80)

## Objective
Find why choosing files in the Scan Label sheet does nothing on macOS, record the cause, and fix it at its source.

## Skills Required
SwiftUI on macOS and XCUITest.

## Acceptance Criteria
- [ ] A macOS reproduction (a UI test driving the open panel) is run on the Mac VM against the old code, and its result recorded.
- [ ] The confirmed cause is named in a code comment at the fix and in the execution summary.
- [ ] The sheet uses one `.fileImporter` with single selection whose target slot is held in state; `grep -rn 'allowsMultipleSelection: true' HealthTracker/Scanning` has no matches.
- [ ] Unreadable files show the slot's inline message instead of failing silently.

## Technical Requirements
`.fileImporter`, security-scoped URLs, `ImageImport.image(contentsOf:)`, `BackupFlow`'s importer higher in the window.

## Input Dependencies
None.

## Output Artifacts
Fixed import path in `CaptureSheet.swift` (combined with task 4's layout).

## Implementation Notes
<details>
Hypotheses, in order: a competing `.fileImporter` from `backupFlow`; the panel opening while the sheet is presenting (`choosesFiles`); silent decode failure. If XCUITest can't drive the panel, cover the completion with a macOS unit test using fixture files, list the panel as unverified and open an issue.
</details>
