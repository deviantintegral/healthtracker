---
id: 4
group: "app"
dependencies: [2]
status: "completed"
created: 2026-12-07
skills:
  - swiftui
  - swift-concurrency
complexity_score: 5
execution_profile: "demanding"
---
# Wire the prepared scan into Scan Label

## Objective
`CaptureSheet` prepares a scan when it opens (prewarming), updates it as photos change (every way a slot changes, on iOS and macOS), and `ScanReviewSheet` reads through it at Read Label. Dismissing either sheet cancels the work. The app passes an `OSSignposter` (subsystem `ca.furrypaws.healthtracker`, category `LabelScanning`).

## Skills Required
SwiftUI, Swift concurrency.

## Acceptance Criteria
- [ ] No visible UI, text, menu or shortcut change.
- [ ] The stubbed Scan Label UI tests go through the prepared path, and a new UI test adds photos, cancels, then scans again.
- [ ] Background scans and label checks keep `scan(front:panel:)`.
- [ ] `scripts/mac-vm/run.sh build` and the Scan Label UI tests pass on a VM (or exit 75, then CI).

## Technical Requirements
SwiftUI state on iOS and macOS; issue #56 and #34 presentation rules stay as they are.

## Input Dependencies
Task 2.

## Output Artifacts
Updated `LabelScanService.swift`, `CaptureSheet.swift`, `ScanReviewSheet.swift`, `ScanFlowTests.swift`.

## Implementation Notes
<details>
Don't cancel from `onDisappear` of the capture form: presenting the camera can fire it on iOS. Cancel from Cancel, and let the prepared scan cancel its work when the sheet's state releases it.
</details>
