---
id: 7
group: "review"
dependencies: [2]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# To Review: clear matching checks, row titles, badge, readable status

## Objective
B17 and D11 (To Review): the runner clears checks whose label matches, correction rows read "Label check: …", the Foods tab and sidebar row carry the attention count, and status text is readable.

## Skills Required
SwiftUI and XCUITest.

## Acceptance Criteria
- [ ] `PendingScanRunner` calls `clearIfLabelMatches` after `live.finish(...)` (and sends no notification for a cleared scan), and at the start of each `runWaitingScans` pass sweeps every ready correction in the store, saving once.
- [ ] `PendingScanStatus.title` returns "Label check: \(food name)" for a correction (localised whole sentence).
- [ ] `PendingScanRow`: an attention status shows an orange triangle icon with its text in secondary colour.
- [ ] `RootView` shows the count of scans with `PendingScanStatus.isAttention` as a badge on the Foods tab (iOS/iPadOS) and Foods sidebar row (macOS); no badge at zero.
- [ ] `-seed-pending-scans` adds a fourth, matching correction; a `BarcodeTests` gate test asserts it isn't listed after launch, the correction row's new title, and the badge; evidence captures To Review and the badge light and dark.
- [ ] `build`, `ios --changed`, `macos --changed` pass (or exit 75).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Scanning/PendingScanRunner.swift`, `PendingScansSection.swift`, `HealthTracker/App/RootView.swift` (TabView and Mac sidebar), `HealthTracker/App/UITestSeed+Barcodes.swift`. The seed runs before `PendingScanRunner.start` (`HealthTrackerApp.swift` ~87-91), so the first pass clears the seeded matching scan.

## Input Dependencies
Task 2 (`clearIfLabelMatches`).

## Output Artifacts
Auto-clearing, new row titles, badge.

## Implementation Notes
<details>
- Clearing isn't a user edit: no `edit(undoManager:)`; use the runner's `save()`.
- Build the matching seed by queueing a correction for a food whose values equal a scanned label (e.g. a hand-made Food with the canned label's values, per 2 tbsp 32 g), `begin()`, `finish(with: .draft(...))`.
- Tests that look up `pending-scan-<title>` for the correction must use the new title (identifiers derive from it; that's expected).
- XCUITest: on iOS read the Foods tab button's `value` for the badge; on macOS the sidebar row's badge text. If one can't be read reliably, assert it in the evidence screenshot and say so.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality; do not test framework behaviour, trivial getters/setters or static configuration. Combine related scenarios into one test where it reads well.
</details>
